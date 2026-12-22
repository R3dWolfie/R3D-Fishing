extends Bot
## tools/shots.sh /folder together[:name,name]: friends on the pier, seen from your own eyes and from beside.
## The friends are made up here, standing where the scene wants them.

const PIER := Vector3(0.0, Scenery.DECK, -52.0)
const HAZEL := 2
const MOSS := 3

var folder := ""
var only := ""
var cam := Camera3D.new()


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(12)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Settings.now.tips = false
	Save.look_of_me = Wardrobe.of_animal("otter")
	Net.play_solo()
	await get_tree().process_frame
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	world.neighbours.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	_friend(HAZEL, "Hazel", "fox", 4)
	_friend(MOSS, "Moss", "rabbit", 12)
	Clock.now = Clock.DAY * 0.3
	for scene: String in ["compass", "map", "holding_out", "taking", "wave", "paw", "high_five", "hug", "hug_beside", "point", "signs", "catch", "help", "give", "box", "photo", "photos", "crank"]:
		if only.is_empty() or scene in only.split(","):
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _friend(id: int, title: String, animal: String, dye: int) -> void:
	var look := Wardrobe.of_animal(animal)
	look.wear = {"neck": ["scarf", dye]}
	Net.roster[id] = {"name": title, "color": dye, "look": {"character": Wardrobe.tidy(look), "rod": Rods.FIRST, "charms": [], "paint": ["", ""], "growth": 0}}
	Net.roster_changed.emit()


func _put(id: int, at: Vector3, toward: Vector3) -> Player:
	var p: Player = world.players[id]
	p.global_position = at
	p.net_position = at
	p.yaw = atan2(-(toward.x - at.x), -(toward.z - at.z))
	p.rotation.y = p.yaw
	p.pitch = 0.0
	return p


func _compass() -> void:
	me().teleport(PIER)
	_put(HAZEL, PIER + Vector3(9, -0.6, -58), PIER)
	_put(MOSS, PIER + Vector3(-24, 0, 38), PIER)
	me().yaw = 0.0
	me().pitch = -0.08
	me().camera.make_current()
	await wait(0.6)
	await _snap("compass")


func _map() -> void:
	me().teleport(PIER)
	_put(HAZEL, PIER + Vector3(120, -1.0, -90), PIER)
	world.players[HAZEL].line = Player.Line.OUT
	_put(MOSS, PIER + Vector3(-60, 0, 70), PIER)
	main.hud.panels.open("map")
	await wait(0.4)
	await _snap("map")
	main.hud.panels.close()
	world.players[HAZEL].line = Player.Line.NONE


## What they'd send: a gesture that began `ago` seconds back.
func _act(id: int, kind: int, other: int, ago: float, at := Vector3.ZERO) -> void:
	world.together.gestures._show(id, kind, other, at, Clock.now - ago)


func _own_eyes() -> void:
	Controls.clean = false
	main.hud._root.show()
	UiKit.clear(main.hud._feed)
	me().camera.make_current()


func _friend_ahead(gap := 1.7) -> Player:
	me().teleport(PIER)
	var hazel := _put(HAZEL, PIER + Vector3(0.25, 0, -gap), PIER)
	_put(MOSS, PIER + Vector3(-1.5, 0, -3.6), PIER)
	face(hazel.global_position + Vector3.UP * 0.95)
	return hazel


func _holding_out() -> void:
	_own_eyes()
	Save.pack = {"carrot": 6, "plank": 34, "daisy": 3, "honey": 2, "stone": 12}
	_friend_ahead()
	me().hold_item("carrot")
	await wait(0.5)
	world.together.hand_over.offer(me(), "carrot", 3)
	await wait(0.6)
	face(world.players[HAZEL].global_position + Vector3.UP * 0.95)
	await _snap("holding_out")
	world.together.hand_over.put_away()
	await wait(0.2)


func _taking() -> void:
	_own_eyes()
	_friend_ahead()
	world.together.hand_over._offer(HAZEL, "honey", 2, 0.0)
	await wait(0.7)
	await _snap("taking")
	world.together.hand_over._offer(HAZEL, "", 0, 0.0)
	await wait(0.2)


func _wave() -> void:
	_own_eyes()
	_friend_ahead(4.5)
	await wait(0.4)
	_act(HAZEL, Gestures.WAVE, 1, 0.3)
	await wait(0.55)
	await _snap("wave")


func _paw() -> void:
	_own_eyes()
	_friend_ahead()
	me().hold("rod")
	_act(HAZEL, Gestures.PAW, 1, 0.0)
	await wait(0.7)
	await _snap("paw")


func _high_five() -> void:
	_own_eyes()
	_friend_ahead(1.35)
	_act(HAZEL, Gestures.CLAP, 1, 0.0)
	_act(1, Gestures.CLAP, HAZEL, 0.0)
	await wait(0.2)
	await _snap("high_five")
	await wait(1.0)


func _hug() -> void:
	_own_eyes()
	_friend_ahead(1.3)
	_act(HAZEL, Gestures.HUG, 1, 0.0)
	_act(1, Gestures.HUG, HAZEL, 0.0)
	await wait(1.1)
	await _snap("hug")
	await wait(2.0)


## Two others, seen by a third.
func _hug_beside() -> void:
	main.hud._root.hide()
	Controls.clean = true
	me().teleport(PIER + Vector3(0, 0, 12))
	_put(HAZEL, PIER + Vector3(-0.40, 0, -0.20), PIER + Vector3(3, 0, -0.2))
	_put(MOSS, PIER + Vector3(0.40, 0, 0.20), PIER + Vector3(-3, 0, 0.2))
	_beside(PIER + Vector3(0.9, 1.3, 3.2), PIER + Vector3(0, 0.85, 0))
	await wait(0.4)
	_act(HAZEL, Gestures.HUG, MOSS, 0.0)
	_act(MOSS, Gestures.HUG, HAZEL, 0.0)
	await wait(1.0)
	await _snap("hug_beside")
	await wait(2.2)
	_act(HAZEL, Gestures.CLAP, MOSS, 0.0)
	_act(MOSS, Gestures.CLAP, HAZEL, 0.0)
	_put(HAZEL, PIER + Vector3(-0.55, 0, 0), PIER)
	_put(MOSS, PIER + Vector3(0.55, 0, 0), PIER + Vector3(-1, 0, 0))
	await wait(0.3)
	await _snap("clap_beside")
	await wait(1.0)


func _point() -> void:
	_own_eyes()
	_friend_ahead(3.4)
	_put(HAZEL, PIER + Vector3(-0.9, 0, -3.2), PIER + Vector3(6, 0, -14))
	var there := Vector3(7.5, 0, -63)
	face(PIER + Vector3(1.4, 0.4, -7))
	await wait(0.3)
	_act(HAZEL, Gestures.POINT, 0, 0.0, there)
	await wait(0.9)
	await _snap("point")
	_act(HAZEL, Gestures.NONE, 0, 0.0)


func _signs() -> void:
	_own_eyes()
	_friend_ahead(3.0)
	_put(MOSS, PIER + Vector3(-1.1, 0, -3.0), PIER)
	world.together.signs.kinds = {HAZEL: BusySigns.WRITING, MOSS: BusySigns.READING}
	await wait(0.6)
	face(PIER + Vector3(-0.4, 1.25, -3.0))
	await wait(0.2)
	await _snap("signs")
	world.together.signs.kinds.clear()


func _catch() -> void:
	_own_eyes()
	_friend_ahead(3.6)
	await wait(0.3)
	world.together.caught(HAZEL, 5, 6.0)
	world.together.caught(MOSS, 0, 0.3)
	await wait(0.8)
	await _snap("catch")
	await wait(3.0)


func _help() -> void:
	_own_eyes()
	me().teleport(PIER + Vector3(0.9, 0, -5.4))
	var hazel := _put(HAZEL, PIER + Vector3(0.1, 0, -7.0), PIER + Vector3(0, 0, -30))
	_put(MOSS, PIER + Vector3(-0.75, 0, -6.6), PIER + Vector3(0.2, 0, -12))
	hazel.line = Player.Line.FIGHT
	hazel.hook = PIER + Vector3(1.5, -1.6, -17)
	hazel.bobber = hazel.hook
	hazel.tension = 0.5
	world.together.landing._held = {1: [HAZEL, 9e9], MOSS: [HAZEL, 9e9]}
	world.together.landing.mine = HAZEL
	press("interact")
	await wait(0.4)
	face(hazel.global_position + Vector3.UP * 1.0)
	await wait(0.4)
	world.together.landing._tugs = {MOSS: Clock.now - 0.1}
	await wait(0.1)
	await _snap("help")
	main.hud._root.hide()
	Controls.clean = true
	_beside(PIER + Vector3(4.2, 1.7, -7.4), PIER + Vector3(0, 0.8, -7.2), 48.0)
	world.together.landing._tugs = {MOSS: Clock.now - 0.05}
	await wait(0.15)
	await _snap("help_beside")
	press("interact", false)
	hazel.line = Player.Line.NONE
	world.together.landing.mine = 0
	world.together.landing._held.clear()
	await wait(0.3)


func _box_at(kind: String, id: int, at: Vector3, yaw: float, data := {}) -> Array:
	return [id, kind, Vector3i.ZERO, 0, at, yaw, data]


func _box() -> void:
	main.hud._root.hide()
	Controls.clean = true
	var photo := _made_photo(PhotoBooth.DECK, 0.3, 1)
	world.base.load_state([_box_at(PictureBox.KIND, 1, PIER, 0.0), _box_at(PictureBox.KIND, 2, PIER + Vector3(1.1, 0, 0), 0.0, {"last": photo})])
	me().teleport(PIER + Vector3(0, 0, 12))
	_put(HAZEL, PIER + Vector3(0, 0, 14), PIER)
	_put(MOSS, PIER + Vector3(1, 0, 14), PIER)
	_beside(PIER + Vector3(0.75, 1.55, 2.5), PIER + Vector3(0.55, 0.85, 0), 44.0)
	await wait(0.8)
	await _snap("box")


func _made_photo(back: int, part: float, season: int) -> String:
	var red := Wardrobe.of_animal("otter")
	red.wear = {"neck": ["scarf", 10]}
	var one := func(n: String, look: Dictionary, x: float, z: float, more := {}) -> Dictionary:
		var w := {"name": n, "look": look, "x": x, "y": 0.0, "z": z, "turn": -0.12 * x, "nod": 0.0}
		w.merge(more)
		return w
	return PictureBox.pack({"who": [one.call("Red", red, -0.75, 2.6, {"held": "catch:kite_ray" if Cookbook.fresh("catch:kite_ray") else "carrot"}),
		one.call("Hazel", Net.roster[HAZEL].look.character, 0.12, 2.5, {"act": Gestures.WAVE}),
		one.call("Moss", Net.roster[MOSS].look.character, 1.0, 2.9, {"act": Gestures.PAW})],
		"day": 12 + season, "part": part, "season": season, "back": back})


## The real thing: count down with friends in front, and the card that comes up.
func _photo() -> void:
	world.base.load_state([_box_at(PictureBox.KIND, 1, PIER, PI)])
	_own_eyes()
	me().teleport(PIER + Vector3(0.75, 0, -3.0))
	_put(HAZEL, PIER + Vector3(-0.7, 0, -2.8), PIER)
	_put(MOSS, PIER + Vector3(0.05, 0, -3.3), PIER)
	Save.give({"daisy": 2})
	me().hold_item("daisy")
	face(PIER + Vector3(0, 1.1, 0))
	await wait(0.4)
	world.together.pictures._count(1, Clock.now + 2.4)
	await wait(1.0)
	await _snap("counting")
	_act(HAZEL, Gestures.WAVE, 0, 0.0)
	await wait(2.2)
	await _snap("photo")
	await wait(0.5)


func _photos() -> void:
	main.hud._root.hide()
	Controls.clean = true
	var rows: Array = [_box_at("wall", 1, Vector3.ZERO, 0.0)]
	rows.clear()
	var i := 0
	for spec: Array in [[PhotoBooth.DECK, 0.3, 0], [PhotoBooth.LAND, 0.62, 2], [PhotoBooth.DECK, 0.85, 3], [PhotoBooth.INSIDE, 0.4, 1]]:
		var data := {"photo": _made_photo(spec[0], spec[1], spec[2]), "picture": 0}
		rows.append(_box_at("picture_large", 10 + i, PIER + Vector3(-1.75 + 1.75 * (i % 3), 0.35 + 1.25 * (i / 3), -1.0), 0.0, data))
		i += 1
	rows.append(_box_at("picture_small", 20, PIER + Vector3(0.1, 1.75, -1.0), 0.0, {"photo": _made_photo(PhotoBooth.LAND, 0.3, 1)}))
	rows.append(_box_at("picture_medium", 21, PIER + Vector3(1.55, 1.7, -1.0), 0.0, {"photo": _made_photo(PhotoBooth.LAND, 0.9, 0)}))
	world.base.load_state(rows)
	me().teleport(PIER + Vector3(0, 0, 12))
	_beside(PIER + Vector3(0, 1.45, 2.3), PIER + Vector3(0, 1.4, -1.0), 62.0)
	await wait(1.6)
	await _snap("photos")
	world.base.load_state([])


func _crank() -> void:
	world.base.load_state([_box_at("hand_crank", 1, PIER + Vector3(0, 0, -1.6), 0.0)])
	_own_eyes()
	me().teleport(PIER)
	_put(HAZEL, PIER + Vector3(0.95, 0, -2.0), PIER + Vector3(0, 0, -1.6))
	_put(MOSS, PIER + Vector3(-3, 0, 8), PIER)
	world.together.signs.kinds = {HAZEL: BusySigns.CRANKING}
	face(PIER + Vector3(0.15, 0.75, -1.6))
	press("interact")
	await wait(1.2)
	await _snap("crank")
	press("interact", false)
	world.together.signs.kinds.clear()
	world.base.load_state([])


func _give() -> void:
	_own_eyes()
	_friend_ahead()
	Save.pack = {"carrot": 6, "plank": 34, "daisy": 3, "honey": 2, "stone": 12, "rope": 4, "copper": 7, "seed_carrot": 5}
	Save.bag = [{"species": 0, "weight": 0.31, "value": 3}, {"species": 5, "weight": 6.0, "value": 40}]
	main.hud.panels.open("give", HAZEL)
	await wait(0.6)
	await _snap("give")
	main.hud.panels.close()


func _beside(at: Vector3, target: Vector3, wide := 44.0) -> void:
	cam.position = at
	cam.look_at(target)
	cam.fov = wide
	cam.make_current()
	cam.reset_physics_interpolation()


func _snap(name_: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var at := folder.path_join(name_ + ".png")
	var err := image.save_png(at)
	if err == OK:
		print("PICTURE ", at, " ", image.get_size())
	else:
		check(false, "could not save %s (%s)" % [at, error_string(err)])
