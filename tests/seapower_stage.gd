extends Bot
## Pictures of sparks under water: tools/shots.sh /folder seapower[:leaf,spring]

const VIEWS := ["new_dark", "new_light", "moods", "place", "pieces", "jars", "leaf", "leaf_top", "spring", "spring_far", "smoker", "cap", "fish", "home", "home_day", "dial", "path", "say_pot", "say_leaf", "say_spring", "say_dial", "say_jar", "say_cap", "air", "air_far", "slope", "wild_before", "wild_after", "ideas", "build", "map"]
const SPRING := Vector3(44, 0, 74)
var out := ""
var only := ""
var shot := Camera3D.new()
var lamp := OmniLight3D.new()
var b: Base
var built := false


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if out.is_empty():
		get_tree().quit(1)
		return
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.pixels = 0
	main._fit_pixels()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	Settings.now.shake = 0.0
	Settings.now.shadows = 1
	Save.player_name = "Hazel"
	Net.play_solo()
	open_test_ideas()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	b = world.base
	Clock.now = Clock.DAY * 3.3
	await wait(0.3)
	world.add_child(shot)
	shot.far = 400.0
	lamp.light_color = Color("fff1cf")
	lamp.omni_range = 14.0
	lamp.light_energy = 0.8
	lamp.position = Vector3(1.2, 1.4, 0.4)
	shot.add_child(lamp)
	for view: String in VIEWS:
		if only and view not in only.split(","):
			continue
		main.hud.set_process(false)
		main.hud._root.hide()
		main.hud.panels.close()
		Controls.clean = true
		Save.pack.clear()
		lamp.show()
		me().hide()
		shot.make_current()
		Clock.now = Clock.DAY * 3.3
		await call("_" + view)
		for f in 6:
			await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var path := out.path_join(view + ".png")
		print("PICTURE  %s (%s)" % [path, error_string(picture.save_png(path))])
	Net.leave()
	finish()


func _look(at: Vector3, to: Vector3, fov := 60.0) -> void:
	me().hands.builder.choose("")          # or its ghost hangs before the camera
	shot.position = at
	shot.look_at(to)
	shot.fov = fov
	me().set_physics_process(false)
	me().global_position = at + Vector3(0, -1.35, 0)
	me().under = at.y < 0.0
	await wait(0.6)


func _add(kind: String, at: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	var id := b._next_id
	b._add(id, kind, Vector3i.ZERO, 0, at, yaw, data, false)
	return b.pieces[id]


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


## A small home beside the Teacup: six pods, a hatch, and everything of ours in it.
func _house() -> void:
	if built:
		return
	built = true
	for x in range(16, 19):
		for z in range(24, 26):
			b._add(b._next_id, "pod", Vector3i(x, -5, z), 0, Vector3.ZERO, 0.0, {}, false)
	b._add(b._next_id, "hatch", Vector3i(18, -5, 25), 0, Vector3.ZERO, 0.0, {}, false)
	b._update_holes()
	var y := Pieces.level_y(-5)
	_add("scrap_pot", Vector3(49.0, y, 71.7), 0.5, {"belly": ["weed", "potato", "spoiled_fish", "weed"], "awake": true, "at": Clock.now})
	_add("granny_jar", Vector3(47.5, y, 74.6), 1.2, {"sparks": 1850.0})
	var spot := SeaPower.wall_spot(b, "home_dial", Vector3(51.4, y, 71.0), 1.3)
	_add("home_dial", spot[0], spot[1])
	_add("warm_basket", Vector3(53.9, y, 72.3), 0.3)
	_add("jelly_lamp", Vector3(47.1, y, 71.3), 0.4)
	_add("rug", Vector3(51.4, y, 73.6), 0.0)
	_add("table", Vector3(51.4, y, 75.6), 0.0)
	_add("pocket_jar", Vector3(51.0, y + 0.78, 75.6), 0.3, {"sparks": 90.0})
	_add("sun_leaf", _ground(58.0, 70.0), 0.6)
	_add("sun_leaf", _ground(60.5, 77.0), 2.0)
	_add("bubble_fish", _ground(56.5, 79.4), 0.4)
	for i in 3:
		_add("jelly_lamp", _ground(60.0 + i * 3.5, 82.0 + i * 1.4), 0.5 * i)
	_add("spring_cap", world.springs.spots[0], 2.4)
	await wait(0.2)
	b.power.rebuild()
	for i in 3:
		b.power.step(1.0, Clock.now)


## A new player's three rooms at night, before and after one pot and one weed.
var _first: Base.Piece


func _new_dark() -> void:
	lamp.hide()
	Clock.now = Clock.DAY * 3.85
	for x in range(-24, -21):
		b._add(b._next_id, "pod", Vector3i(x, -5, 26), 0, Vector3.ZERO, 0.0, {}, false)
	Save.give({"weed": 3})
	me().hold("rod")
	_first = _add("scrap_pot", Pieces.center(Vector3i(-24, -5, 26)) + Vector3(0.2, 0, -0.5), 0.9)
	b.power.step(1.0, Clock.now)
	await _stand(Pieces.center(Vector3i(-22, -5, 26)) + Vector3(-1.2, 0.1, 0.9), _first.pos + Vector3.UP * 0.6)


func _new_light() -> void:
	lamp.hide()
	Clock.now = Clock.DAY * 3.85
	Save.give({"weed": 2})
	_first.data["belly"] = ["weed"]
	for i in 3:
		b.power.step(1.0, Clock.now)
	await _stand(Pieces.center(Vector3i(-22, -5, 26)) + Vector3(-1.2, 0.1, 0.9), _first.pos + Vector3.UP * 0.6)
	await wait(1.2)


## The dial's three moods and asleep, side by side.
func _moods() -> void:
	lamp.light_energy = 0.0
	var mid := _ground(-24.0, 26.0) + Vector3.UP * 0.4
	for i in 4:
		var p := Base.Piece.new()
		p.id = 9000 + i
		p.kind = "home_dial"
		p.pos = mid + Vector3((i - 1.5) * 1.15, 0, 0)
		p.node = Node3D.new()
		b.add_child(p.node)
		p.node.position = p.pos
		SeaLooks.furnish(b, p, p.node, StaticBody3D.new())
		p.parts.dial.set_instance_shader_parameter("dial_flow", Vector4(0, 0, [0.0, 0.05, 0.4, 0.8][i], 0.0 if i == 0 else 1.0))
		p.parts.dial.set_instance_shader_parameter("dial_day", Vector4([0.9, 0.55, 0.5, 0.3][i], [0.0, 0.05, 0.5, 1.0][i], [0.0, 0.0, 0.5, 1.0][i], Clock.NIGHT_AT))
	await _look(mid + Vector3(0, 1.6, 3.3), mid + Vector3(0, 1.42, 0), 54.0)


## The hammer with a leaf: gold where the sun is good.
func _place() -> void:
	await _house()
	Save.tools.append("hammer")
	me().hold("hammer")
	me().hands.builder.choose("sun_leaf")
	var at := _ground(53.0, 65.0)
	await _stand(at + Vector3(-0.4, 1.2, -3.4), at)
	me().hands.builder.choose("")
	me().hands.builder.choose("sun_leaf")
	await wait(0.4)


## The pieces side by side on the beach.
func _pieces() -> void:
	lamp.light_energy = 0.0
	var at := Vector3(-24.0, 0, 12.0)
	var row := ["scrap_pot", "warm_basket", "bubble_fish", "jelly_lamp"]
	var mine: Array[Base.Piece] = []
	for i in row.size():
		mine.append(_add(row[i], _ground(at.x + (i - 1.5) * 1.45, at.z), 0.12 * (i - 1.5), {"belly": ["weed", "weed"], "awake": true} if i == 0 else {}))
	for p in mine:
		SeaLooks.reading(p, Vector4i(30, 100, 0, 0), 0.0)
	b.power.set_process(false)
	b.set_physics_process(false)
	var mid := _ground(at.x, at.z)
	await _look(mid + Vector3(0.2, 1.7, 4.3), mid + Vector3(0, 0.68, 0), 62.0)
	b.set_physics_process(true)
	b.power.set_process(true)


func _jars() -> void:
	lamp.light_energy = 0.0
	var mid := _ground(-24.0, 19.0)
	var g := _add("granny_jar", _ground(-24.9, 19.0), 0.2, {"sparks": 2100.0})
	var j := _add("spark_bank", _ground(-23.2, 19.0), 0.0, {"sparks": 500.0})
	var s := _add("pocket_jar", _ground(-22.2, 19.3), 0.3, {"sparks": 80.0})
	b.power.rebuild()
	b.power.step(1.0, Clock.now)
	for p: Base.Piece in [g, j, s]:
		b._dress(p)
	await _look(mid + Vector3(0.3, 1.7, 3.8), mid + Vector3(0.2, 0.7, 0), 58.0)


func _leaf() -> void:
	await _house()
	lamp.hide()
	await _look(_ground(55.0, 66.0) + Vector3(0, 1.2, 0), _ground(58.4, 71.0) + Vector3(0, 5.6, 0), 80.0)


func _leaf_top() -> void:
	await _house()
	lamp.hide()
	await _look(Vector3(54.6, 1.9, 66.4), Vector3(58.4, 0.1, 70.4), 58.0)


func _spring() -> void:
	lamp.hide()
	var i := 3
	var at := world.springs.spots[i]
	await _look(at + Vector3(2.7, 1.7, 3.4), at + Vector3(0, 0.75, 0), 62.0)


func _spring_far() -> void:
	lamp.hide()
	var at := world.springs.spots[7]
	await _look(at + Vector3(17, 6, 17), at + Vector3(0, 3.0, 0), 70.0)


func _smoker() -> void:
	lamp.hide()
	var at := world.springs.spots[17]
	await _look(at + Vector3(3.6, 2.2, 4.4), at + Vector3(0, 1.0, 0), 66.0)


func _cap() -> void:
	await _house()
	var at := world.springs.spots[0]
	await _look(at + Vector3(2.4, 1.6, -3.0), at + Vector3(0, 0.75, 0), 55.0)


func _fish() -> void:
	await _house()
	lamp.hide()
	var at := _ground(56.5, 79.4)
	for p: Base.Piece in b.pieces.values():
		if p.kind == "bubble_fish":
			SeaLooks.reading(p, Vector4i(0, 100, 0, 0), 0.0)
	b.set_physics_process(false)
	await _look(at + Vector3(2.0, 1.3, 3.0), at + Vector3(-0.2, 1.1, 0), 62.0)
	b.set_physics_process(true)


func _home() -> void:
	await _house()
	lamp.hide()
	Clock.now = Clock.DAY * 3.85
	b.power.step(1.0, Clock.now)
	await wait(0.7)
	await _look(Vector3(54.6, -9.5, 75.9), Vector3(49.0, -10.5, 72.0), 74.0)


func _home_day() -> void:
	await _house()
	lamp.hide()
	await _look(Vector3(53.6, -9.5, 76.0), Vector3(48.0, -10.5, 72.4), 74.0)


func _dial() -> void:
	await _house()
	Clock.now = Clock.DAY * 3.55
	HomeDial.forget()
	await wait(0.8)
	var spot: Base.Piece
	for p: Base.Piece in b.pieces.values():
		if p.kind == "home_dial":
			spot = p
	await _look(spot.pos + Vector3(0.45, 1.55, 1.7), spot.pos + Vector3(0.2, 1.4, 0), 46.0)


func _path() -> void:
	await _house()
	lamp.hide()
	Clock.now = Clock.DAY * 3.85
	b.power.step(1.0, Clock.now)
	await _look(_ground(70.0, 88.0) + Vector3(0, 2.0, 0), Vector3(54.0, -10.0, 76.0), 70.0)


# ------------------------------------------------------------------ what they say

func _hud() -> void:
	main.hud._root.show()
	main.hud.set_process(true)
	Controls.clean = false
	me().camera.make_current()
	lamp.hide()


func _stand(at: Vector3, to: Vector3) -> void:
	me().set_physics_process(true)
	me().teleport(at)
	me().oxygen = Save.tank_seconds()
	await wait(0.3)
	face(to)
	_hud()
	await wait(0.7)


func _say_pot() -> void:
	await _house()
	Save.give({"weed": 6})
	me().hold_item("weed")
	await _stand(Vector3(50.6, -11.1, 73.4), Vector3(49.0, -10.6, 71.7))


func _say_leaf() -> void:
	await _house()
	var at := _ground(58.0, 70.0)
	await _stand(at + Vector3(-1.2, 0.6, -1.8), at + Vector3(0, 0.4, 0))


func _say_spring() -> void:
	me().hold("rod")
	var at := world.springs.spots[4]
	await _stand(at + Vector3(2.0, 1.2, 2.4), at + Vector3(0, 0.3, 0))


func _say_dial() -> void:
	await _house()
	Save.give({"potato": 1})
	me().hold_item("potato")
	await _stand(Vector3(51.4, -11.1, 73.8), Vector3(51.4, -9.7, 70.6))


func _say_jar() -> void:
	await _house()
	Save.give({"pocket_jar": 1})
	Save.pocket_jars = [40.0]
	me().hold_item("pocket_jar")
	await _stand(Vector3(49.6, -11.1, 74.6), Vector3(47.5, -10.4, 74.6))


func _say_cap() -> void:
	await _house()
	var at := world.springs.spots[0]
	await _stand(at + Vector3(1.6, 0.4, -2.2), at + Vector3(0, 0.6, 0))


## A wild stream between the corals, 7 to 15 m down.
func _stream() -> Vector3:
	for row: Array in world.reef.bubble_streams():
		if row[0].y < -7.0 and row[0].y > -15.0:
			return row[0]
	return Vector3.ZERO


## With a snout full of bubbles, and the bar filling.
func _air() -> void:
	me().hold("rod")
	var foot := _stream()
	await _stand(foot + Vector3(0.5, 0.6, 0.5), foot + Vector3(0, 2.6, 0))
	me().set_physics_process(true)
	for i in 14:
		me().global_position = foot + Vector3(0.5, 0.6, 0.5)
		me().velocity = Vector3.ZERO
		me().oxygen = 16.0
		await get_tree().physics_frame


func _air_far() -> void:
	me().hold("rod")
	var foot := _stream()
	await _stand(foot + Vector3(13.0, 1.6, 6.0), foot + Vector3(0, 1.5, 0))
	me().oxygen = 12.0
	await wait(0.6)


## Pieces on sloping ground: the round stones under them.
func _slope() -> void:
	lamp.hide()
	var best := Vector3.ZERO
	for i in 900:
		var a := i * 0.21
		var at := _ground(cos(a) * (20.0 + i * 0.02), sin(a) * (20.0 + i * 0.02))
		if at.y > 1.5 and at.y < 5.0 and world.terrain.slope(at.x, at.z) > 0.28 and world.terrain.slope(at.x, at.z) < 0.42 and not world.harvest.covers(at, 3.0):
			best = at
			break
	_add("scrap_pot", best, 0.4)
	_add("granny_jar", _ground(best.x + 2.0, best.z), 0.0, {"sparks": 900.0})
	await _look(best + Vector3(1.0, 1.4, 4.4), best + Vector3(1.0, 0.4, 0), 55.0)


## A thick patch of wild kelp, and the same with a pod in it.
func _kelp_patch() -> Vector3:
	var best := Vector3.ZERO
	var most := 0
	var clear := world.find_children("*", "WildClear", true, false)
	for wild: WildClear in world.get_children().filter(func(n: Node) -> bool: return n is WildClear):
		for c: Vector2i in wild._things:
			var kelp: Array = wild._things[c].filter(func(t: Array) -> bool: return t[4] > 4.0 and t[2].origin.y < -9.0)
			if kelp.size() > most and Vector2(c * 8).distance_to(Vector2(50, 74)) > 40.0:
				most = kelp.size()
				best = kelp[0][2].origin
	print("NOTE  %d kelp in the thickest 8 m, %d" % [most, clear.size()])
	return best


func _wild_before() -> void:
	lamp.hide()
	var at := _kelp_patch()
	await _look(at + Vector3(7.5, 4.2, 7.5), at + Vector3(0, 2.4, 0), 62.0)


func _wild_after() -> void:
	lamp.hide()
	var at := _kelp_patch()
	var c := Pieces.cell_of(at + Vector3(0, 1.6, 0))
	for x in 2:
		for z in 2:
			b._add(b._next_id, "pod", c + Vector3i(x, 0, z), 0, Vector3.ZERO, 0.0, {}, false)
	_add("sun_leaf", _ground(Pieces.center(c).x - 4.0, Pieces.center(c).z + 1.5), 0.8)
	await wait(0.2)
	await _look(at + Vector3(7.5, 4.2, 7.5), at + Vector3(0, 2.4, 0), 62.0)


func _ideas() -> void:
	me().set_physics_process(true)
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.3)
	_hud()
	main.hud.panels.open_idea("sea_sun")
	await wait(0.4)
	main.hud.panels._scroll.scroll_vertical = 4000
	await wait(0.2)


func _build() -> void:
	me().set_physics_process(true)
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.3)
	_hud()
	main.hud.panels.tab = "Power"
	main.hud.panels.open("build")
	await wait(0.4)
	var list: Array[Node] = main.hud.panels.find_children("*", "ScrollContainer", true, false)
	if not list.is_empty():
		list[0].scroll_vertical = 4000
	await wait(0.3)


func _map() -> void:
	me().set_physics_process(true)
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.3)
	Save.springs_found = WarmSprings.LIST.map(func(s: Array) -> String: return s[0])
	_hud()
	main.hud.panels.open("map")
	await wait(0.3)
