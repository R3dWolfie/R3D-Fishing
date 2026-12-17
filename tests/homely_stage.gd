extends Control
## A day and dusk look at the house and garden pieces.

const PAGES := [
	["round_window", "glass_wall", "half_wall", "gate", "glass_floor", "skylight"],
	["ramp", "fireplace", "sofa", "tall_clock", "kitchen", "wall_lantern"],
	["wall_shelf", "curtains", "hammock", "porch_swing", "deck_chair", "parasol"],
	["hot_tub", "wind_chime", "bird_house", "rose_trellis", "garden_light", "stepping_stones"],
	["frog_pond"],
]

class Tile:
	var card := VBoxContainer.new()
	var view := SubViewport.new()
	var base := Base.new()
	var piece := Base.Piece.new()
	var room := Environment.new()
	var key := DirectionalLight3D.new()
	var fill := DirectionalLight3D.new()
	var label := Label.new()

var _sheet := ColorRect.new()
var _gallery := GridContainer.new()
var _tiles: Array[Tile] = []

const TILE := Vector2i(276, 276)
const SPACE := 12
const MARGIN := 20


func _ready() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if out.is_empty():
		get_tree().quit(1)
		return
	get_window().content_scale_size = Vector2i(900, 600)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_sheet)
	_sheet.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_gallery)
	_gallery.position = Vector2(24, 18)
	_gallery.columns = 3
	_gallery.add_theme_constant_override("h_separation", 12)
	_gallery.add_theme_constant_override("v_separation", 12)
	var sheets := {}
	var size := TILE * 5 + Vector2i.ONE * (SPACE * 4 + MARGIN * 2)
	var next := 0
	for page in PAGES.size():
		_clear_tiles()
		for kind: String in PAGES[page]:
			_tiles.append(_tile(kind))
		for dusk: bool in [false, true]:
			_light(dusk)
			for frame in 5:
				await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			if not sheets.has(dusk):
				var sheet := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGB8)
				sheet.fill(_sheet.color)
				sheets[dusk] = sheet
			for i in _tiles.size():
				var index := next + i
				var src := Rect2i(Vector2i(_tiles[i].card.global_position), TILE)
				var dst := Vector2i.ONE * MARGIN + Vector2i(index % 5, index / 5) * (TILE + Vector2i.ONE * SPACE)
				sheets[dusk].blit_rect(image, src, dst)
			var path := "%s/homely-%d-%s.webp" % [out, page + 1, "dusk" if dusk else "day"]
			var error := image.save_webp(path, true, 0.94)
			print("PICTURE  %s (%s)" % [path, error_string(error)])
			if error != OK:
				get_tree().quit(1)
				return
		next += _tiles.size()
	for dusk: bool in sheets:
		var path := "%s/homely-%s.webp" % [out, "dusk" if dusk else "day"]
		var error: Error = sheets[dusk].save_webp(path, true, 0.94)
		print("PICTURE  %s (%s)" % [path, error_string(error)])
		if error != OK:
			get_tree().quit(1)
			return
	_clear_tiles()
	await get_tree().process_frame
	await get_tree().process_frame
	get_tree().quit()


func _clear_tiles() -> void:
	for tile in _tiles:
		_gallery.remove_child(tile.card)
		tile.card.queue_free()
	_tiles.clear()


func _tile(kind: String) -> Tile:
	var tile := Tile.new()
	_gallery.add_child(tile.card)
	var holder := SubViewportContainer.new()
	tile.card.add_child(holder)
	tile.view.size = Vector2i(276, 241)
	tile.view.own_world_3d = true
	tile.view.render_target_update_mode = SubViewport.UPDATE_ONCE
	tile.view.msaa_3d = Viewport.MSAA_2X
	holder.add_child(tile.view)
	tile.label.text = Pieces.LIST[kind].name
	tile.label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.label.add_theme_font_override("font", UiKit.FONT)
	tile.label.add_theme_font_size_override("font_size", 29)
	tile.card.add_child(tile.label)
	tile.view.add_child(tile.base)
	tile.base.set_process(false)
	tile.base.set_physics_process(false)
	tile.base.power.set_process(false)

	var room := WorldEnvironment.new()
	tile.room.background_mode = Environment.BG_COLOR
	tile.room.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	room.environment = tile.room
	tile.view.add_child(room)
	tile.key.rotation_degrees = Vector3(-47, -33, 0)
	tile.key.shadow_enabled = true
	tile.view.add_child(tile.key)
	tile.fill.rotation_degrees = Vector3(-29, 122, 0)
	tile.view.add_child(tile.fill)

	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var size: Vector3 = _bounds(kind)
	var wide := tile.view.size.aspect()
	var focus := Vector3.UP * (size.y * 0.46 - (0.15 if kind in ["glass_floor", "skylight"] else 0.0))
	camera.size = maxf(1.61, maxf(size.y * 1.10 + size.z * 0.42, size.x * 1.13 / wide + 0.56))
	if kind in ["ramp", "hot_tub", "stepping_stones", "deck_chair", "parasol", "porch_swing", "rose_trellis", "tall_clock", "wall_shelf"]:
		camera.size *= 1.12
	var lift := 5.9 if kind in ["frog_pond", "hot_tub", "glass_floor", "stepping_stones", "skylight"] else 3.9
	camera.position = focus + (Vector3(8.2, 3.9, 6.8) if kind == "ramp" else Vector3(2.6, lift, 10.0))
	tile.view.add_child(camera)
	camera.look_at(focus)
	camera.make_current()

	var p := tile.piece
	p.id = Homely.NEW.find(kind) + 1
	p.kind = kind
	p.node = Node3D.new()
	p.node.rotation.y = -0.19 if kind == "porch_swing" else 0.0
	tile.base.add_child(p.node)
	var body := StaticBody3D.new()
	p.node.add_child(body)
	if kind == "ramp":
		tile.base._mesh(p.node, Pieces.plain(kind))
	else:
		Homely.furnish(tile.base, p, p.node, body)
	if kind == "fireplace":
		p.data["on"] = true
	Homely.dress(tile.base, p)
	_plinth(tile, size)
	if Pieces.LIST[kind].get("wall_prop", false):
		_wall(tile)
	if kind in ["round_window", "glass_wall"]:
		_window_garden(tile)
	return tile


func _bounds(kind: String) -> Vector3:
	match kind:
		"round_window", "glass_wall", "curtains": return Vector3(3.0, 2.5, 0.45)
		"gate", "half_wall": return Vector3(3.05, 1.14, 0.57)
		"glass_floor": return Vector3(3.11, 0.3, 3.1)
		"skylight": return Vector3(3.46, 1.16, 3.46)
		"ramp": return Vector3(2.45, 2.53, 2.35)
		"parasol": return Vector3(2.53, 2.33, 2.53)
		"wall_shelf": return Vector3(1.95, 2.26, 0.62)
	var size: Vector3 = Pieces.LIST[kind].size
	return size


func _plinth(tile: Tile, size: Vector3) -> void:
	var k := MeshKit.new()
	var kind := tile.piece.kind
	var w := maxf(0.65, size.x * 0.53)
	var deep := maxf(0.45, size.z * 0.55)
	var c := Color("ac7655")
	if kind == "glass_floor":
		deep = 1.58
		c = Color("5c9690")
		Homely._soft(k, Vector3(0, -0.42, 0), Vector3(w * 2.0, 0.18, deep * 2.0), 0.08, c)
		for x: float in [-1.435, 1.435]:
			Homely._soft(k, Vector3(x, -0.218, 0), Vector3(0.2, 0.35, 3.2), 0.06, c.darkened(0.22))
		var mesh := FishMesh.get_mesh(2)
		var fish := tile.base._mesh(tile.base, mesh)
		var box := mesh.get_aabb()
		fish.basis = Basis(Vector3.BACK, -0.7) * Basis(Vector3.UP, 1.29)
		fish.scale = Vector3.ONE * 0.93 / box.size.length()
		fish.position = Vector3(0.41, -0.219, 0.59) - fish.basis * box.get_center()
		var smaller := tile.base._mesh(tile.base, FishMesh.get_mesh(0))
		smaller.rotation = Vector3(0, -0.74, 1.05)
		smaller.scale *= 0.41 / smaller.mesh.get_aabb().size.length()
		smaller.position = Vector3(-0.68, -0.206, 0.22) - smaller.basis * smaller.mesh.get_aabb().get_center()
		for i in 8:
			k.blob(Vector3(-1.19 + i * 0.34, -0.35, -0.86 + sin(i * 2.59) * 0.25), Vector3(0.13, 0.085, 0.14), Color("8eb6a3"), 4, 8)
	else:
		if kind in ["frog_pond", "garden_light", "rose_trellis", "stepping_stones", "bird_house"]:
			c = Color("879669")
		if kind == "skylight":
			Homely._soft(k, Vector3(0, -0.479, 0), Vector3(2.98, 0.25, 2.98), 0.11, c)
			for x: float in [-1.31, 1.31]:
				for z: float in [-1.31, 1.31]:
					Homely._soft(k, Vector3(x, -0.25, z), Vector3(0.17, 0.37, 0.17), 0.06, Homely.OAK)
		else:
			Homely._soft(k, Vector3(0, -0.123, 0), Vector3(w * 2.0 + 0.11, 0.246, deep * 2.0 + 0.16), 0.118, c)
			for j in 7:
				var x := (j - 3) * w * 0.263
				var z := deep * 0.87 * (-1.0 if j % 2 == 0 else 1.0)
				k.blob(Vector3(x, 0.008, z), Vector3(0.065, 0.017, 0.045), c.darkened(0.16), 4, 7)
	tile.base._mesh(tile.base, k.commit())


func _wall(tile: Tile) -> void:
	var k := MeshKit.new()
	var curtain := tile.piece.kind == "curtains"
	var col := Color("cbb19c")
	var height := 2.23 if curtain else 2.17
	if curtain:
		for x: float in [-1.225, 1.225]:
			Homely._soft(k, Vector3(x, height * 0.5, -0.254), Vector3(0.4, height, 0.12), 0.05, col)
		for y: float in [0.229, 2.11]:
			Homely._soft(k, Vector3(0, y, -0.254), Vector3(2.65, 0.43 if y < 1.0 else 0.23, 0.12), 0.05, col)
	else:
		var width := 1.77 if tile.piece.kind == "wall_shelf" else 0.8
		Homely._soft(k, Vector3(0, height * 0.5, -0.244), Vector3(width, height, 0.133), 0.064, col)
		for j in 3:
			var y := (j + 1) * height / 4.0
			Homely._soft(k, Vector3(0, y, -0.17), Vector3(width * 0.92, 0.018, 0.018), 0.006, col.darkened(0.12))
	tile.base._mesh(tile.base, k.commit())
	if tile.piece.kind == "wall_shelf":
		var pot := tile.base._mesh(tile.base, Pieces.sample("vase"))
		pot.position = Vector3(-0.43, 1.466, -0.032)
		pot.scale *= 0.69


func _window_garden(tile: Tile) -> void:
	var k := MeshKit.new()
	var height := 0.75 if tile.piece.kind == "round_window" else 0.31
	Homely._soft(k, Vector3(0, height - 0.22, -0.6), Vector3(2.41, 0.12, 0.61), 0.053, Homely.OAK)
	for j in 3:
		var at := Vector3((j - 1) * 0.55, height, -0.65)
		k.blob(at, Vector3(0.216, 0.201, 0.176), Homely.CLAY, 6, 10)
		for i in 6:
			var a := i * 2.399
			var stem := at + Vector3(0, 0.067, 0)
			var tip := stem + Vector3(cos(a) * 0.198, 0.31 + i % 3 * 0.09, sin(a) * 0.143)
			k.rod(stem, tip, 0.018, 0.012, 6, Homely.LEAF)
			k.blob(tip, Vector3(0.073, 0.121, 0.065), Homely.LEAF.lightened(i % 3 * 0.12), 4, 8)
			if i % 2 == 0:
				Homely._pin(k, tip + Vector3.UP * 0.1, 0.04, Homely.CREAM)
	tile.base._mesh(tile.base, k.commit())


func _light(dusk: bool) -> void:
	_sheet.color = Color("342e49") if dusk else Color("f5e7ce")
	Clock.now = Clock.DAY * (0.729 if dusk else 0.285)
	Homely.sky()
	RenderingServer.global_shader_parameter_set("wind", Wind.weather(Clock.now, Clock.DAY))
	for tile in _tiles:
		tile.room.background_color = Color("4b425f") if dusk else Color("e4d2b6")
		tile.room.ambient_light_color = Color("bbc6ee") if dusk else Color("fff0d8")
		tile.room.ambient_light_energy = 0.66 if dusk else 0.81
		tile.key.light_color = Color("c5d7fb") if dusk else Color("fff0d0")
		tile.key.light_energy = 0.46 if dusk else 0.99
		tile.fill.light_color = Color("f4b0b6") if dusk else Color("d2f3ef")
		tile.fill.light_energy = 0.37 if dusk else 0.32
		if tile.piece.kind == "garden_light":
			tile.piece.parts.light.visible = dusk
		if tile.piece.kind in ["bird_house", "frog_pond"]:
			var bird := tile.piece.kind == "bird_house"
			var id := tile.piece.id
			var offset := (19.4 if dusk else 2.3) - Clock.now - id * 2.39 if bird else (16.4 if dusk else 6.7) - Clock.now - id * 2.3
			var animal: MeshInstance3D = tile.piece.parts.animal
			animal.set_instance_shader_parameter("homely_motion", Vector4(Homely.Move.BIRD if bird else Homely.Move.FROG, id, offset, 0))
		tile.label.add_theme_color_override("font_color", Color("fff0ce") if dusk else Color("5a403d"))
		tile.view.render_target_update_mode = SubViewport.UPDATE_ONCE
