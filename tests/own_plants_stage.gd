extends Bot
## tools/shots.sh /folder own_plants[:name,name]: beds with plants people could really get, one at
## night, the sign, the plant book, one to sit on, an islander's bed. `film` writes a picture for
## every frame of a night in the garden: two crops, the new one, its sign and its name.

const SCENES := ["melon", "tomato", "carrot", "corn", "kale", "radish", "pumpkin", "peas", "sign", "book", "seat", "abroad", "night"]

var folder := ""
var only := ""
var cam := Camera3D.new()
var spot := Vector3.ZERO
var yaw := 0.35
var b: Base
var _shot := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if folder.is_empty():
		finish()
		return
	seed(47)
	await start()
	b = world.base
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.shadows = 2
	for look: Array in [["pixels", 600], ["edges", 1]]:
		Settings.now[look[0]] = look[1]
		Settings._apply(look[0])
	Net.play_solo()
	await wait(0.2)
	world.lurker.set_physics_process(false)
	world.add_child(cam)
	cam.far = 900.0
	Save.food = 60
	Save.drink = 60
	for idea: String in ["flowers", "farm_stand", "ducks", "bees", "little_friends"]:
		Ideas.grant(idea)
	Settings.now.tips = false
	world.neighbours.visits.process_mode = Node.PROCESS_MODE_DISABLED      # nobody walks through the picture
	spot = _flat_spot()
	spot = _clear(_clear(spot), 6)      # here no wild flower comes up through the bed
	for scene: String in SCENES + ["film"]:
		if only.is_empty() and scene != "film" or scene in only.split(","):
			_pictures(scene != "film")
			await call("_" + scene)
	Net.leave()
	await get_tree().process_frame
	finish()


func _pictures(on: bool) -> void:
	Controls.clean = on
	me().set_physics_process(not on)
	me().hands.set_physics_process(not on)


## A level grassy place near the beach with nothing in the way.
func _flat_spot() -> Vector3:
	var best := Vector3(4.0, world.terrain.height(4.0, -27.0), -27.0)
	var worst := INF
	for x in range(-44, 44, 2):
		for z in range(-44, 24, 2):
			var y := world.terrain.height(x, z)
			if y < 1.8 or y > 7.0 or Vector2(x - Scenery.SHOP.x, z - Scenery.SHOP.z).length() < 12.0:
				continue
			var rough := 0.0
			for dx in range(-6, 7, 2):
				for dz in range(-6, 7, 2):
					rough += absf(world.terrain.height(x + dx, z + dz) - y)
			if rough < worst and not world.harvest.covers(Vector3(x, y, z), 6.0):
				worst = rough
				best = Vector3(x, y, z)
	return best


## Near there, but with no stone or bush under the bed.
func _clear(from: Vector3, skip := 0) -> Vector3:
	for i in 60:
		var far := 1.5 + i * 0.09
		var at := from + Vector3(cos(i * 2.4), 0, sin(i * 2.4)) * far
		at.y = world.terrain.height(at.x, at.z)
		var free := at.y > 1.6
		for j in world.harvest.spots.size():
			if world.harvest.is_there(j) and world.harvest.spots[j].distance_squared_to(at) < 2.4 * 2.4:
				free = false
				break
		var ball := SphereShape3D.new()
		ball.radius = 1.7
		var look := PhysicsShapeQueryParameters3D.new()
		look.shape = ball
		look.transform.origin = at + Vector3.UP * 1.95
		if free and get_viewport().world_3d.direct_space_state.intersect_shape(look, 4).is_empty():
			skip -= 1
			if skip < 0:
				return at
	return from


func _ground(local: Vector3) -> Vector3:
	var at := spot + Basis(Vector3.UP, yaw) * Vector3(local.x, 0, local.z)
	at.y = world.terrain.height(at.x, at.z) + local.y
	return at


static func own(base: String, shape := 0, color := 0, color2 := 0, pattern := 0, quirk := 0) -> String:
	return OwnPlants.id_of({"base": base, "shape": shape, "color": color, "color2": color2, "pattern": pattern, "quirk": quirk})


## A bed as it stands after some mornings: ripe ones, a young one, a free place.
func _bed(crops: Array, grown := []) -> Dictionary:
	var plots: Array = []
	for i in 6:
		var crop: String = crops[i]
		plots.append(Garden.empty() if crop.is_empty() else Garden.plant(crop, 0, grown[i] if i < grown.size() else 1.0, 0.95 * (grown[i] if i < grown.size() else 1.0)))
	return {"plots": plots, "moisture": 0.62, "rich": 2, "garden_turn": 1 << 40}


func _name(id: String, words := "", by := "Hazel") -> void:
	OwnPlants.known[id] = {"name": words, "by": by, "key": "", "n": OwnPlants.known.size() + 1, "sold": 0.0, "at": Clock.now}
	OwnPlants.learn(id)
	OwnPlants.rename(id)


func _place(rows: Array) -> void:
	b.load_state(rows)
	await wait(0.6)


func _time(part: float) -> void:
	for day in range(9, 60):
		var t := (day + part) * Clock.DAY
		if Seasons.of(day + 1) == Seasons.SUMMER and Weather.intensity(t) < 0.01 and Weather.intensity(t - 60.0) < 0.01:
			world.clock._set_now.rpc(t)
			break
	world.festivals._tick = 0.0
	world.seasons._left = 0.0
	await wait(0.7)


func _pose(at: Vector3, target: Vector3, wide: float) -> void:
	me().teleport(spot + Basis(Vector3.UP, yaw) * Vector3(0, 0.2, -14))
	cam.make_current()
	cam.global_position = at
	cam.look_at(target)
	cam.fov = wide
	cam.reset_physics_interpolation()


func _snap(name_: String) -> void:
	await wait(0.4)
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.save_webp(folder.path_join(name_ + ".webp"), true, 0.92)
	print("PICTURE ", name_, " ", image.get_size())


## One bed with the plant itself in the middle of the picture, its parents beside it.
func _portrait(name_: String, id: String, crops: Array, grown: Array, things: Array, part: float) -> void:
	await _time(part)
	OwnPlants.known.clear()
	for crop: String in crops:
		if OwnPlants.is_own(crop):
			_name(crop)
	var rows: Array = [[1, "planter", Vector3i.ZERO, 0, _ground(Vector3.ZERO), yaw, _bed(crops, grown)]]
	for i in things.size():
		rows.append([2 + i, things[i][0], Vector3i.ZERO, 0, _ground(things[i][1]), yaw + (things[i][2] if things[i].size() > 2 else 0.0), things[i][3] if things[i].size() > 3 else {}])
	await _place(rows)
	_pose(_ground(Vector3(0.35, 1.42, 1.62)), _ground(Vector3(0.0, 0.50, 0.0)), 48.0)
	print("SEEN ", name_, ": ", OwnPlants.auto_name(id), ", ", OwnPlants.looks_words(id))
	await _snap(name_)


func _melon() -> void:
	var id := own("melon", OwnPlants.Shape.SQUARE)
	await _portrait("melon", id, ["melon", "potato", "", "", id, "carrot"], [1.0, 1.0, 0, 0, 1.0, 0.6], [["barrel", Vector3(-1.9, 0, -0.9), 0.0, {"water": 6}]], 0.24)


func _tomato() -> void:
	var id := own("tomato", OwnPlants.Shape.CHAIR)
	await _portrait("tomato", id, ["", "pumpkin", "tomato", "pea", id, "tomato"], [0, 1.0, 1.0, 0.5, 1.0, 0.7], [["fence", Vector3(0, 0, -1.5)]], 0.22)


func _carrot() -> void:
	var id := own("carrot", 0, 5, 0, 0, OwnPlants.Quirk.GLOWS)
	await _portrait("carrot", id, ["bluebell", "carrot", "bluebell", "", id, ""], [1.0, 1.0, 1.0], [["garden_light", Vector3(1.75, 0, -0.5)]], 0.71)


func _corn() -> void:
	var id := own("sweetcorn", OwnPlants.Shape.HEART, 7, 8, OwnPlants.Pattern.SPOTTED)
	await _portrait("corn", id, ["tulip", "sweetcorn", "", "radish", id, "tulip"], [1.0, 1.0, 0, 1.0, 1.0, 0.8], [], 0.3)


func _kale() -> void:
	var id := own("kale", 0, 6, 0, 0, OwnPlants.Quirk.PURRS)
	await _portrait("kale", id, ["lavender", "", "kale", "kale", id, "lavender"], [1.0, 0, 1.0, 0.6, 1.0, 0.9], [["campfire", Vector3(-1.9, 0, -0.5), 0.0, {"on": true}]], 0.26)


func _radish() -> void:
	var id := own("radish", OwnPlants.Shape.STAR, 3, 0, 0, OwnPlants.Quirk.HAT)
	await _portrait("radish", id, ["", "sunflower", "radish", "radish", id, "sunflower"], [0, 1.0, 1.0, 0.5, 1.0, 0.7], [["scarecrow", Vector3(-1.75, 0, -0.9), 0.4]], 0.2)


func _pumpkin() -> void:
	var id := own("pumpkin", 0, 8, 1, OwnPlants.Pattern.DIPPED, OwnPlants.Quirk.FLOATS)
	await _portrait("pumpkin", id, ["poppy", "", "daisy", "", id, "pumpkin"], [1.0, 0, 1.0, 0, 1.0, 1.0], [["bird_house", Vector3(1.8, 0, -0.9)]], 0.33)


func _peas() -> void:
	var id := own("pea", OwnPlants.Shape.SQUARE, 13, 11, OwnPlants.Pattern.STRIPED)
	await _portrait("peas", id, ["pea", "potato", "pea", "", id, "potato"], [1.0, 1.0, 0.7, 0, 1.0, 1.0], [], 0.28)


func _sign() -> void:
	var id := own("melon", OwnPlants.Shape.SQUARE, 7)
	await _time(0.25)
	OwnPlants.known.clear()
	await _place([[1, "planter", Vector3i.ZERO, 0, _ground(Vector3.ZERO), yaw, _bed(["melon", "potato", "", "", id, "tulip"])]])
	_pictures(false)
	me().camera.make_current()
	me().teleport(_ground(Vector3(0.1, 0.05, 1.15)))
	await wait(0.3)
	face(Garden.at(b.pieces[1], 4) + Vector3.UP * 0.12)
	await wait(0.4)
	await _snap("sign")


func _book() -> void:
	await _sign()
	OwnPlants.known.clear()
	var all := [["melon", 2, 0, 0, 0, 0, "Boxmelon"], ["carrot", 0, 5, 0, 0, 1, "Moonstick"], ["tomato", 8, 0, 0, 0, 0, "The Armchair"], ["sweetcorn", 6, 7, 8, 2, 0, ""], ["kale", 0, 6, 0, 0, 5, "Gerald"],
		["radish", 5, 3, 0, 0, 8, "Sunday"], ["pumpkin", 0, 8, 1, 3, 4, "Uppy"], ["pea", 2, 13, 11, 1, 0, ""], ["tomato", 4, 14, 3, 4, 2, "Hmm"], ["potato", 6, 9, 0, 0, 7, "Eek"], ["melon", 5, 1, 8, 5, 3, "Hopper"], ["carrot", 5, 7, 0, 0, 0, ""], ["sweetcorn", 0, 11, 8, 1, 6, "Old Sock"]]
	for i in all.size():
		var row: Array = all[i]
		_name(own(row[0], row[1], row[2], row[3], row[4], row[5]), row[6], ["Hazel", "Moss", "Clover"][i % 3])
	b.own_plants.page = own("carrot", 0, 5, 0, 0, 1)
	main.hud.panels.open(OwnPlantPage.KIND)
	await wait(1.2)
	await _snap("book")
	main.hud.panels.close()


func _seat() -> void:
	await _time(0.3)
	OwnPlants.known.clear()
	var ids := [own("tomato", 8), own("melon", 8, 7, 0, 0, 5), own("carrot", 8), own("pumpkin", 8, 5, 3, 1)]
	var rows: Array = [[1, "planter", Vector3i.ZERO, 0, _ground(Vector3(0, 0, -2.0)), yaw, _bed(["tomato", "", "pumpkin", ids[0], "", "tomato"], [1.0, 0, 1.0, 1.0, 0, 0.6])]]
	for i in ids.size():
		rows.append([2 + i, OwnSeat.KIND, Vector3i.ZERO, 0, _ground(Vector3(-1.5 + i * 1.0, 0, 0.15 * (i % 2))), yaw - 0.2 + 0.13 * i, OwnSeat.fresh(ids[i])])
	await _place(rows)
	_pose(_ground(Vector3(0.3, 1.5, 3.1)), _ground(Vector3(0.0, 0.35, -0.3)), 50.0)
	await _snap("seat")


func _abroad() -> void:
	await _time(0.3)
	OwnPlants.known.clear()
	var ids := [own("melon", 2, 7), own("carrot", 0, 5, 0, 0, 1), own("tomato", 6, 3)]
	for isle in 5:
		b.own_plants.abroad.rows[isle] = ids.map(func(id: String) -> Array: return [id, Clock.now - Clock.DAY * 3.0])
		var site: IsleSite = world.isles.sites[isle]
		var at := OwnAbroad.spot(site)
		if not at.is_finite():
			print("FAIL  no room on isle ", isle)
			continue
		b.own_plants.abroad._tick = 0.0
		me().teleport(at + Vector3(0, 6, 9))
		var look := (at - site.home).normalized()
		cam.make_current()
		cam.global_position = at + Vector3(look.x, 0, look.z).normalized() * 2.6 + Vector3.UP * 1.7
		cam.look_at(at + Vector3.UP * 0.35)
		cam.fov = 60.0
		await wait(1.6)
		await _snap("abroad%d" % isle)


func _night() -> void:
	await _time(0.84)
	OwnPlants.known.clear()
	var ids := [own("melon", 0, 7, 0, 0, 1), own("carrot", 0, 5, 0, 0, 1), own("tomato", 6, 0, 0, 0, 1), own("radish", 5, 3, 0, 0, 1), own("kale", 0, 10, 0, 0, 1), own("sweetcorn", 0, 0, 0, 0, 1)]
	for id: String in ids:
		_name(id)
	await _place([[1, "planter", Vector3i.ZERO, 0, _ground(Vector3.ZERO), yaw, _bed(ids)]])
	_pose(_ground(Vector3(0.4, 1.5, 2.3)), _ground(Vector3(0.0, 0.45, 0.0)), 50.0)
	await _snap("night")


# ------------------------------------------------------------------ the film

func _process(_delta: float) -> void:
	if _shot == 0:
		return
	_shoot(_shot)
	_shot += 1


func _shoot(n: int) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_jpg(folder.path_join("f%05d.jpg" % n), 0.94)


## Time runs fast for a while, everything in the bed along with it.
func _hurry(days: float, seconds: float) -> void:
	var left := seconds
	while left > 0.0:
		await get_tree().process_frame
		var step := get_process_delta_time()
		left -= step
		var u := 1.0 - maxf(0.0, left) / seconds
		var much := days * Clock.DAY * step / seconds * (6.0 * u * (1.0 - u))
		Clock.now += much
		b._run(much, false)
		for p: Base.Piece in b.pieces.values():      # somebody waters it and pulls the weeds
			if p.data.has("plots"):
				p.data.moisture = 0.7
				for plot: Dictionary in p.data.plots:
					plot.erase("weed")


func _turn_to(at: Vector3, seconds: float) -> void:
	var p := me()
	var from := Vector2(p.yaw, p.pitch)
	face(at)
	var to := Vector2(p.yaw, p.pitch)
	to.x = from.x + wrapf(to.x - from.x, -PI, PI)
	var left := seconds
	while left > 0.0:
		left -= get_physics_process_delta_time()
		var u := smoothstep(0.0, 1.0, 1.0 - maxf(0.0, left) / seconds)
		p.yaw = lerpf(from.x, to.x, u)
		p.pitch = lerpf(from.y, to.y, u)
		await get_tree().physics_frame


func _film() -> void:
	main.hud.deeds.visible = false
	await _time(0.55)
	OwnPlants.known.clear()
	Save.pack = {}
	Save.money = 64
	Settings.now.captions = false
	# A bed whose next night gives a square melon.
	var want := own("melon", OwnPlants.Shape.SQUARE)
	var turn := (Clock.day()) * 8
	var bed_id := 0
	for id in range(1, 4000):
		var rolls: Array = []
		for i in 8:
			rolls.append(Garden.roll(id, 0 * 6 + 2, turn, 71 + i))
		if OwnPlants.child("melon", "potato", [], rolls) == want:
			bed_id = id
			break
	print("BED ", bed_id)
	var d := _bed(["melon", "", "potato", "", "", ""])
	for i in [3, 4, 5]:
		d.plots[i] = Garden.empty(0, true)
	d.erase("garden_turn")
	d["rich"] = 0
	d["moisture"] = 0.7
	await _place([[bed_id, "planter", Vector3i.ZERO, 0, _ground(Vector3.ZERO), yaw + PI, d]])
	var p: Base.Piece = b.pieces[bed_id]
	me().camera.make_current()
	me().teleport(_ground(Vector3(0.0, 0.05, 1.45)))
	Save.tools = ["rod", "axe", "can", "hoe", "hammer"]
	me().hold("can")
	me().can_water = 3
	face(Garden.at(p, 1) + Vector3.UP * 0.02)
	await wait(5.0)                    # the names of the place and the tool have gone by
	_shot = 1
	await wait(1.0)
	await _turn_to(Garden.at(p, 2) + Vector3.UP * 0.02, 0.8)
	await wait(2.6)
	await _turn_to(Garden.at(p, 1) + Vector3.UP * 0.02, 0.8)
	await wait(0.5)
	await _hurry(0.55, 4.6)
	await wait(1.6)
	await _hurry(1.14, 5.4)
	print("STANDS ", p.data.plots[1])
	await wait(1.4)
	tap("interact")
	await wait(0.7)
	var field := _field()
	if field != null:
		for i in "Boxmelon".length():
			field.text = "Boxmelon".left(i + 1)
			field.caret_column = i + 1
			await wait(0.11)
		await wait(0.6)
		field.text_submitted.emit(field.text)
	await wait(1.6)
	tap("interact")
	await wait(2.2)
	print("FRAMES ", _shot)
	_shot = 0


func _field(node: Node = null) -> LineEdit:
	var at: Node = main.hud.panels if node == null else node
	if at is LineEdit:
		return at
	for child in at.get_children():
		var found := _field(child)
		if found != null:
			return found
	return null
