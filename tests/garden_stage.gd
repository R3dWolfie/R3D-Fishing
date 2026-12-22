extends Bot
## Crop plates and garden scenes for tools/shots.sh.

const PLATES := {
	"crops_roots": ["potato", "carrot", "pea"],
	"crops_vines": ["tomato", "pumpkin", "flax"],
	"flowers_meadow": ["daisy", "poppy", "tulip"],
	"flowers_pier": ["sunflower", "bluebell", "lavender"],
	"flowers_crossed": ["peachbloom", "plum_bell", "honey_spire"],
	"crops_shade": ["glowcap", "glow", "strawberry"],
}
const STEPS := ["Just planted", "Sprouting", "Leafy", "In flower", "Ripe"]
const BOARD := Color("e6c5a1")
const TYPE := Color("56392e")

var output := ""
var only := ""
var stage: Node3D
var camera: Camera3D
var caption: CanvasLayer
var _wood := Scenery.material()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			output = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	get_window().mode = Window.MODE_WINDOWED
	get_window().size = Vector2i(900, 600)
	get_window().content_scale_size = Vector2i(900, 600)
	Mods.use([Mods.read("res://examples/mods/strawberry_bay")])
	for key: String in PLATES:
		if _wants(key):
			await _plate(key, PLATES[key])
	if _wants("garden_tools"):
		await _tools()
	if _wants("mixed_bed") or _wants("giant_pumpkin") or _wants("compost_bin") or _wants("scarecrow") or only == "ui":
		if is_instance_valid(stage):
			stage.queue_free()
			caption.queue_free()
		await _in_game()
	finish()


func _wants(name_: String) -> bool:
	return only.is_empty() or name_ in only.split(",")


func _studio() -> void:
	if is_instance_valid(stage):
		stage.queue_free()
		caption.queue_free()
	stage = Node3D.new()
	add_child(stage)
	caption = CanvasLayer.new()
	add_child(caption)
	camera = Camera3D.new()
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.background_color = Color("e9cfaa")
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.ambient_light_color = Color("ffe4c6")
	camera.environment.ambient_light_energy = 0.47
	camera.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	stage.add_child(camera)
	camera.make_current()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.position = Vector3(0, 8.7, 8.8)
	camera.look_at(Vector3.ZERO)
	camera.size = 6.0
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-54, -32, 0)
	sun.light_color = Color("fff1d7")
	sun.light_energy = 0.88
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 22.0
	stage.add_child(sun)
	RenderingServer.global_shader_parameter_set("wind", Wind.weather(155.0, Clock.DAY))
	RenderingServer.global_shader_parameter_set("daylight", 0.85)
	var floor_ := MeshKit.new()
	floor_.box(Vector3(0, -0.16, 0), Vector3(24, 0.22, 24), BOARD)
	_show(floor_.commit(), Vector3.ZERO, _wood)


func _show(mesh: Mesh, where: Vector3, material: Material, turn := 0.0, size := 1.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.position = where
	mi.scale = Vector3.ONE * size
	mi.rotation.y = turn
	stage.add_child(mi)
	return mi


func _label(words: String, at: Vector2, size: int, color := TYPE, centered := false) -> Label:
	var l := UiKit.label(words, size, color, false)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.add_child(l)
	l.position = at
	if centered:
		l.position.x -= l.get_combined_minimum_size().x * 0.5
	return l


func _plate(key: String, crops: Array) -> void:
	_studio()
	var subtitle: String = {
		"crops_roots": "Potato, carrot and peas",
		"crops_vines": "Tomato, pumpkin and flax",
		"flowers_meadow": "Daisy, poppy and tulip",
		"flowers_pier": "Sunflower, bluebell and lavender",
		"flowers_crossed": "Peachbloom, plum bell and honey spire",
		"crops_shade": "Glowcap, glow bait and Strawberry Bay",
	}[key]
	_label(subtitle, Vector2(450, 25), 33, TYPE, true)
	for x in 5:
		_label(STEPS[x], Vector2(237 + x * 137, 65), 22, Color("75503b"), true)
	for i in crops.size():
		var id: String = crops[i]
		var z := -1.51 + i * 2.14
		var strip := MeshKit.new()
		strip.blob(Vector3(0.55, -0.039, z), Vector3(3.53, 0.083, 0.59), Color("bb8155"), 7, 20)
		strip.blob(Vector3(0.55, -0.011, z), Vector3(3.43, 0.078, 0.52), Color("d19e69"), 7, 20)
		_show(strip.commit(), Vector3.ZERO, _wood)
		_label("Strawberry" if id == "strawberry" else Items.CROPS[id].name, Vector2(26, 174 + i * 150), 25)
		for j in 5:
			var place := Vector3(-2.13 + j * 1.37, 0.12, z)
			_show(GardenLooks.soil(0.63, false, false), place, _wood, -0.25 * j, 1.50)
			_show(GardenLooks.crop(id, j), place, Scenery.moving(Scenery.Motion.STEM), -0.30 + 0.21 * i, 1.22)
	await _snap(key)


func _tools() -> void:
	_studio()
	_label("From the garden", Vector2(450, 42), 39, TYPE, true)
	var models := [
		["hoe", "Stone hoe"],
		["weed", "Weed"],
		["compost", "Compost"],
		["roast_carrot", "Roast carrots"],
		["pea_bowl", "Pea bowl"],
		["peachbloom", "Peachbloom"],
		["plum_bell", "Plum bell"],
		["honey_spire", "Honey spire"],
	]
	for i in models.size():
		var at := Vector3((float(i % 4) - 1.5) * 1.91, 0.14, -1.85 if i < 4 else 1.40)
		var mat := MeshKit.new()
		mat.blob(at - Vector3.UP * 0.14, Vector3(0.67, 0.082, 0.59), Color("d2a071"), 6, 14)
		_show(mat.commit(), Vector3.ZERO, _wood)
		var node := _show(Items.mesh_of(models[i][0]), at, _wood, -0.15, 1.10)
		if i < 3:
			node.rotation.x = -0.62
			node.position.y += 0.19
		elif i > 4:
			node.position.y += 0.42
		else:
			node.position.y += 0.37
			node.rotation.x = 0.21
		var words := Vector2(163 + (i % 4) * 191, 218 if i < 4 else 453)
		_label(models[i][1], words, 23, TYPE, true)
	await _snap("garden_tools")


func _in_game() -> void:
	await start()
	Settings.now.pixels = 0
	Settings.now.fov = 62.0
	main._fit_pixels()
	var b := world.base
	Net.play_solo()
	Net.set_rule("free_building", true)
	Net.set_rule("free_ideas", true)
	world.lurker.set_physics_process(false)
	Save.tools = Items.HOTBAR.duplicate()
	Save.money = 500
	Save.pack = {"seed_carrot": 3, "seed_pea": 3, "seed_tomato": 6}
	for flower: String in Items.FLOWERS:
		Save.pack[flower] = 3
	var middle := Vector3(0, 1.32, -51.6)
	var east := Vector3(2.32, 1.32, -51.8)
	var north := Vector3(0.02, 1.32, -53.10)
	var bed := {"moisture": 0.56, "rich": 2}
	Garden.prepare(bed)
	bed.moisture = 0.57
	bed.rich = 2
	for i in Garden.PLACES:
		bed.plots[i] = Garden.plant(["tomato", "sunflower", "pea", "carrot", "bluebell", "lavender"][i], 0, [1.0, 1.0, 0.83, 0.68, 1.0, 0.86][i], 0.66)
	bed.plots[3]["weed"] = true
	var giant := {}
	Garden.prepare(giant)
	giant.moisture = 0.67
	giant.plots[1] = Garden.plant("pumpkin", 0, 1.0, 1.0)
	giant.plots[2] = Garden.plant("pumpkin", 0, 1.0, 1.0)
	giant.plots[1]["giant"] = 2
	giant.plots[2]["giant"] = 1
	giant.plots[3] = Garden.plant("pumpkin", 0, 0.76, 0.57)
	giant.plots[4] = Garden.plant("pumpkin", 0, 1.0, 0.71)
	var df := {}
	Garden.prepare(df)
	for i in Garden.PLACES:
		df.plots[i] = Garden.plant(Items.FLOWERS[i + 3], 0, 1.0, 0.77)
	var figure := Vector3(1.03, 1.32, -50.6)
	b.load_state([
		[1, "planter", Vector3i.ZERO, 0, middle, 0.08, bed],
		[2, "planter", Vector3i.ZERO, 0, north, -0.17, giant],
		[3, "planter", Vector3i.ZERO, 0, Vector3(-2.05, 1.32, -50.4), 0.20, df],
		[4, "compost_bin", Vector3i.ZERO, 0, Vector3(-1.05, 1.32, -52.95), 0.30, {"scraps": 5, "compost_left": 0.18, "lid_at": Clock.DAY * 0.035}],
		[5, "scarecrow", Vector3i.ZERO, 0, east, -0.33, {}],
		[6, "floor", Vector3i(1, 0, -17), 0, Vector3.ZERO, 0.0, {}],
		[7, "floor", Vector3i(-1, 0, -17), 0, Vector3.ZERO, 0.0, {}],
		[8, "vase", Vector3i.ZERO, 0, Vector3(-1.0, 1.32, -50.5), 0.0, {"flower": "peachbloom"}],
		[9, "figurine", Vector3i.ZERO, 0, figure, 0.2, {"species": 0, "paint": 8}],
	])
	b.set_physics_process(false)
	Controls.clean = true
	me().set_physics_process(false)
	me()._shadow.hide()
	me()._critter.hide()
	if _wants("mixed_bed"):
		await _pose(Vector3(0.36, 3.77, -48.48), middle + Vector3(0.10, 0.31, -0.03), 0.14)
		await _snap("mixed_bed")
	if _wants("giant_pumpkin"):
		await _pose(Vector3(0.62, 3.23, -55.15), north + Vector3(0.18, 0.43, 0), 0.20)
		await _snap("giant_pumpkin")
	if _wants("compost_bin"):
		var bin: Base.Piece = b.pieces[4]
		bin.data.lid_at = Clock.DAY * 0.0755 - 0.44
		GardenLooks.dress(b, bin)
		await _pose(Vector3(-1.72, 2.82, -51.0), bin.pos + Vector3(0, 0.67, 0), 0.0755)
		await _snap("compost_bin")
	if _wants("scarecrow"):
		await _pose(Vector3(1.24, 2.68, -49.37), east + Vector3(0, 0.98, 0), 0.21)
		await _snap("scarecrow")
	if only == "ui":
		await _menus(b)
	Controls.clean = false


func _menus(b: Base) -> void:
	Controls.clean = false
	var panels: Panels = main.hud.panels
	for menu: Array in [["paint", 0], ["vase", 8], ["shop", 0], ["planter", 1]]:
		panels.open(menu[0], menu[1])
		await wait(0.20)
		var frame: Control = panels.get_child(0).get_child(0)
		check(panels.get_viewport_rect().grow(1.0).encloses(frame.get_global_rect()), "%s fits the window" % menu[0])
		await _snap("ui_%s" % menu[0])
		panels.close()
	var dock_cell := Vector3i(1, 0, -18)
	b._add(10, ShipDock.HOUSE, dock_cell, 2, Vector3.ZERO, 0.0, {}, false)
	me().teleport(Vector3(0.67, 1.35, -54.0))
	world.shipyard.buy(10, "build", Shipyard.price(Ship.KINDS.walnut.cost))
	var ship := world.shipyard.moored(10)
	if ship != null:
		ship.build_left = 0.0
		ship.berth = Ship.Berth.HELD
		panels.open("dock", 10)
		await wait(0.20)
		check(panels.get_viewport_rect().grow(1.0).encloses(panels.get_child(0).get_child(0).get_global_rect()), "paint choices fit in the dock window")
		await _snap("ui_dock")
		panels.close()
	else:
		check(false, "the dock opens its painted ship controls")
	var menu: Menu = main.menu
	menu._character()
	await wait(0.2)
	var page: CharacterPage = menu._root.find_children("*", "CharacterPage", true, false)[0]
	page.select_tab("hat")
	page._pick("straw_hat")
	await wait(0.2)
	var last: Button = page._swatches[-1]
	check(page._swatches.size() == Wardrobe.COLORS.size() and last.is_visible_in_tree() and page.get_viewport_rect().encloses(last.get_global_rect()), "the wardrobe shows all appended colours inside the window")
	await _snap("ui_clothes")


func _pose(eye: Vector3, at: Vector3, time: float) -> void:
	Clock.now = Clock.DAY * time
	me().teleport(eye - Vector3.UP * Player.EYE)
	face(at)
	await wait(0.24)


func _snap(name_: String) -> void:
	await RenderingServer.frame_post_draw
	var file := "%s/%s.png" % [output, name_]
	var picture := get_viewport().get_texture().get_image()
	check(picture.save_png(file) == OK, "%s (%s)" % [name_, picture.get_size()])
