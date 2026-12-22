extends Control
## Pattern sheets and cutaway rooms, lit with the game materials.

const NAMES := ["Tea by the window", "The reading room", "A place to come home", "Lantern light", "The compass room", "Things we found", "Keepsakes", "A cosy bed"]
const FILES := ["tea-room", "reading-room", "coat-room", "lantern-room", "compass-room", "keepsake-room", "keepsake-shelf", "cosy-bed"]
const BACK := [Color("e4b18e"), Color("aebfbb"), Color("c4c49d"), Color("696b8e"), Color("92b0c0"), Color("d9a98f"), Color("b7a6c4"), Color("c9a2a0")]
const SHOWN := ["sea_glass_rose", "pumpkin", "tomato", "charm_star", "lavender_honey", "sea_glass_blue"]
const INK := Color("463137")
const PAPER := Color("f6e4c4")
const Y := Pieces.DATUM
const ROSE := Color("c87060")
const IVY := Color("749456")
const HONEY := Color("c99863")
const MID := Vector3(1.5, Y + 0.82, 1.36)

var _out := ""
var _only := ""
var _id := 0
var _view: SubViewport
var _base: Base
var _camera: Camera3D
var _page: Control
var _key: DirectionalLight3D
var _env: Environment


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			_only = arg.trim_prefix("--only=")
	get_window().content_scale_size = Vector2i(900, 600)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if name == "WallsBenchmark":
		await _benchmark()
	elif _only == "picker":
		await _picker()
	else:
		if _out.is_empty():
			get_tree().quit(1)
			return
		for floor_sheet in [false, true]:
			var file := "floors" if floor_sheet else "wallpaper"
			if _only.is_empty() or file in _only.split(","):
				_patterns(floor_sheet)
				await _snap(file)
		for i in NAMES.size():
			if _only.is_empty() or FILES[i] in _only.split(","):
				_room(i)
				await _snap(FILES[i])
	_clear()
	await get_tree().process_frame
	get_tree().quit()


func _picker() -> void:
	var game: Node = load("res://main.tscn").instantiate()
	game.name = "Main"
	get_tree().root.add_child.call_deferred(game)
	await game.ready
	Net.play_solo()
	Save.give({"paper_roller": 1, "paper_roll": 9, "daisy": 3, "bluebell": 5})
	var player: Player = game.world.me
	player.teleport(Vector3(0.2, Y + 0.06, -48.0))
	player.hold("paper_roller")
	await get_tree().process_frame
	var panel: Panels = game.hud.panels
	panel.open("paper")
	await _snap("picker-wallpaper")
	player.hands.room.page = "Floors"
	panel._show()
	await _snap("picker-floors")
	player.hands.room.palette_slot = 1
	panel._show()
	await _snap("picker-colours")
	panel.close()
	Net.leave()
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit()


func _clear() -> void:
	if is_instance_valid(_page):
		remove_child(_page)
		_page.queue_free()
	_id = 0


func _background(color: Color) -> void:
	_clear()
	_page = ColorRect.new()
	_page.color = color
	add_child(_page)
	_page.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _label(title: String, at: Vector2, size: int, color: Color) -> Label:
	var label := UiKit.label(title, size, color, false)
	label.add_theme_font_override("font", UiKit.FONT)
	label.position = at
	_page.add_child(label)
	return label


func _patterns(floors: bool) -> void:
	_background(Color("e8d4ad") if floors else Color("f1debd"))
	_label("Floor patterns" if floors else "Wallpaper and ceiling patterns", Vector2(33, 15), 39, INK)
	var card_size := Vector2(199, 149 if floors else 120)
	var start := 16 if floors else 0
	for i in (12 if floors else 16):
		var at := Vector2(33, 81) + Vector2(i % 4, i / 4) * (card_size + Vector2(12, 8))
		var card := Panel.new()
		card.position = at
		card.size = card_size
		card.add_theme_stylebox_override("panel", UiKit.box(Color("b58261"), Color("a57456"), 8))
		_page.add_child(card)
		var pattern := start + i
		var finish := RoomFinishes.pack(pattern, RoomFinishes.PALETTES[pattern])
		var swatch := RoomPicker._swatch(finish, card_size.y - 35.0)
		swatch.position = at + Vector2(5, 5)
		swatch.size = card_size - Vector2(10, 35)
		if pattern == 15:
			swatch.material.set_shader_parameter("zoom", 1.4)
		_page.add_child(swatch)
		var title := RoomPicker._name(pattern)
		_label(title, at + Vector2(9, card_size.y - 30), 24, Color("fff1d2"))


func _space(back: Color) -> void:
	_background(back)
	var holder := SubViewportContainer.new()
	_page.add_child(holder)
	holder.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.stretch = true
	_view = SubViewport.new()
	_view.own_world_3d = true
	_view.size = Vector2i(900, 600)
	_view.msaa_3d = Viewport.MSAA_2X
	_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	holder.add_child(_view)
	_base = Base.new()
	_view.add_child(_base)
	_base.set_process(false)
	_base.set_physics_process(false)
	_base.power.set_process(false)
	_base.water.set_process(false)

	var we := WorldEnvironment.new()
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = back
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.ambient_light_color = Color("ffdfbb")
	_env.ambient_light_energy = 0.66
	we.environment = _env
	_view.add_child(we)
	_key = DirectionalLight3D.new()
	_key.rotation_degrees = Vector3(-54, -30, 0)
	_key.light_color = Color("fff0d1")
	_key.light_energy = 1.08
	_key.shadow_enabled = true
	_view.add_child(_key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-24, 118, 0)
	fill.light_color = Color("d2e8e9")
	fill.light_energy = 0.43
	_view.add_child(fill)
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_view.add_child(_camera)
	_camera.make_current()


func _set_camera(focus: Vector3, step: Vector3, wide: float) -> void:
	_camera.position = focus + step
	_camera.size = wide
	_camera.look_at(focus)


func _struct(kind: String, cell: Vector3i, dir: int, pattern: int, side: int, palette := Vector3i(-1, -1, -1)) -> Base.Piece:
	_id += 1
	var data := {}
	if pattern >= 0:
		var colors: Vector3i = RoomFinishes.PALETTES[pattern] if palette.x < 0 else palette
		data[RoomFinishes.key(side)] = Vector2i(RoomFinishes.pack(pattern, colors), -1)
	_base._put(_id, kind, cell, dir, Vector3.ZERO, 0.0, data)
	var p: Base.Piece = _base.pieces[_id]
	var root := Node3D.new()
	p.node = root
	root.position = Pieces.center(cell)
	if Pieces.LIST[kind].slot == "edge":
		var edge := Base.edge_key(cell, dir)
		root.transform = Transform3D(Basis(Vector3.UP, PI / 2 if edge.w == 2 else 0.0), Base._edge_mid(edge))
	_base.add_child(root)
	var body := StaticBody3D.new()
	root.add_child(body)
	match kind:
		"round_window", "glass_wall", "glass_floor", "half_wall":
			Homely.furnish(_base, p, root, body)
		"skylight":
			Homely.furnish(_base, p, root, body, 0)
		"roof":
			_base._mesh(root, Pieces.roof(0))
		"window":
			_base._mesh(root, Pieces.plain(kind))
			_base._mesh(root, Pieces.plain("window_pane"), _base._glass)
		"door":
			_base._mesh(root, Pieces.plain(kind))
			_base._mesh(root, Pieces.plain("door_leaf")).position.x = -0.62
		_:
			_base._mesh(root, Pieces.plain(kind))
	return p


func _furniture(kind: String, pos: Vector3, yaw := 0.0, data := {}) -> Base.Piece:
	_id += 1
	var p := Base.Piece.new()
	p.id = _id
	p.kind = kind
	p.pos = pos + Vector3.UP * Y
	p.yaw = yaw
	p.data = data
	p.node = Node3D.new()
	p.node.position = p.pos
	p.node.rotation.y = yaw
	_base.add_child(p.node)
	var body := StaticBody3D.new()
	p.node.add_child(body)
	if kind in RoomFurniture.PIECES:
		RoomFurniture.furnish(_base, p, p.node, body)
		RoomFurniture.dress(p, {})
	elif kind in Homely.NEW:
		Homely.furnish(_base, p, p.node, body)
		Homely.dress(_base, p)
	else:
		_base._mesh(p.node, Pieces.plain(kind))
	_base._paint(p)
	return p


func _plinth(wide: int) -> void:
	var length := wide * Pieces.CELL
	var center := (wide - 1) * Pieces.CELL * 0.5
	var k := MeshKit.new()
	Homely._soft(k, Vector3(center, Y - 0.33, center), Vector3(length + 0.41, 0.52, length + 0.41), 0.18, Color("875747"))
	Homely._soft(k, Vector3(center, Y - 0.142, center), Vector3(length + 0.29, 0.18, length + 0.29), 0.08, HONEY)
	for x: float in [-1.53, length - 1.47]:
		for z: float in [-1.53, length - 1.47]:
			k.blob(Vector3(x, Y - 0.16, z), Vector3.ONE * 0.073, RoomFurniture.GOLD, 6, 10)
	_base._mesh(_base, k.commit())


func _room(index: int) -> void:
	_space(BACK[index])
	Clock.now = Clock.DAY * (0.82 if index == 3 else 0.23)
	Homely.sky()
	var wide := 3 if index == 4 else 2
	var floor_pattern: int = [21, 17, 23, 16, 22, 18, 26, 18][index]
	for x in wide:
		for z in wide:
			_struct("floor", Vector3i(x, 0, z), 0, floor_pattern, 0)
	_plinth(wide)
	match index:
		0:
			_struct("wall", Vector3i.ZERO, 3, 1, 1, Vector3i(0, 2, 6))
			_struct("round_window", Vector3i.RIGHT, 3, 1, 1, Vector3i(0, 2, 6))
			_struct("half_wall", Vector3i.ZERO, 2, 8, 1)
			_furniture("window_seat", Vector3(3.0, 0.0, -0.94))
			_furniture("cushion_table", Vector3(1.05, 0, 1.35), -0.21)
			_furniture("picture_medium", Vector3(-0.43, 1.13, -1.28), 0, {"picture": 1})
			_furniture("wall_plant", Vector3(0.77, 1.17, -1.12))
			_furniture("tall_clock", Vector3(-0.83, 0, -0.34))
			_tea(Vector3(1.01, 0.53, 1.16))
			_planter(Vector3(4.02, 0, 2.51), 0.92)
			_planter(Vector3(2.79, 0.07, -2.07), 0.72)
			_set_camera(MID, Vector3(7.5, 5.3, 10.5), 7.5)
		1:
			_struct("wall", Vector3i.ZERO, 3, 6, 1, Vector3i(10, 4, 11))
			_struct("glass_wall", Vector3i.RIGHT, 3, -1, 1)
			_struct("wall", Vector3i.ZERO, 2, 6, 1, Vector3i(10, 4, 11))
			_furniture("long_curtains", Vector3(3, 0.1, -1.22))
			for i in 3:
				_furniture("book_ledge", Vector3(i - 1.0, 1.53, -1.21))
			_furniture("sofa", Vector3(-0.14, 0, -0.77))
			_furniture("wall_lantern", Vector3(-1.19, 0, 0.35), PI * 0.5)
			_furniture("rug", Vector3(1.87, 0.012, 1.06), -0.17)
			_furniture("rocking_chair", Vector3(3.10, 0, 0.54), -0.6)
			_furniture("table", Vector3(-0.38, 0, 0.69), 0.13)
			_tea(Vector3(-0.37, 0.79, 0.72))
			_planter(Vector3(4.1, 0, 2.63), 0.88)
			_set_camera(MID, Vector3(8.0, 5.7, 10.3), 7.65)
		2:
			_struct("wall", Vector3i.ZERO, 3, 4, 1, Vector3i(6, 5, 7))
			_struct("door", Vector3i.RIGHT, 3, 4, 1, Vector3i(6, 5, 7))
			_struct("half_wall", Vector3i.ZERO, 2, 9, 1)
			_furniture("coat_rack", Vector3(-0.42, 0.74, -1.17), 0,
				{"rack_clothes": [["raincoat", 10], ["scarf", 1], ["straw_hat", 10]]})
			_furniture("round_mirror", Vector3(0.77, 1.11, -1.27))
			_furniture("room_screen", Vector3(3.32, 0, 2.12), 0.21)
			_furniture("bench", Vector3(0.09, 0, 0.08), 0.29)
			_furniture("chest", Vector3(3.96, 0, 0.32), -0.06)
			_furniture("picture_small", Vector3(1.77, 1.51, -1.27), 0, {"picture": 0})
			_planter(Vector3(-0.58, 0, -0.85), 0.75)
			_planter(Vector3(3.98, 0, 3.28), 0.68)
			_set_camera(MID, Vector3(8.7, 5.55, 10.2), 7.6)
		3:
			_env.ambient_light_color = Color("e7cadd")
			_env.ambient_light_energy = 0.51
			_key.light_energy = 0.76
			_key.light_color = Color("f9cec6")
			_struct("wall", Vector3i.ZERO, 3, 12, 1, Vector3i(10, 3, 12))
			_struct("window", Vector3i.RIGHT, 3, 12, 1, Vector3i(10, 3, 12))
			_struct("wall", Vector3i.ZERO, 2, 12, 1, Vector3i(10, 3, 12))
			_struct("floor", Vector3i.UP, 0, 7, 1, Vector3i(10, 12, 11))
			_furniture("paper_lamp", Vector3(0.63, 1.713, 0.91))
			_furniture("bed", Vector3(1.1, 0, -0.33), PI * 0.5)
			_furniture("wall_plant", Vector3(2.07, 1.11, -1.12))
			_furniture("picture_medium", Vector3(-0.55, 1.06, -1.26), 0, {"picture": 2})
			_furniture("room_screen", Vector3(3.32, 0, 2.06), -0.64)
			_furniture("chest", Vector3(0.55, 0, 2.82), -0.19)
			_planter(Vector3(3.87, 0, -0.80), 0.78)
			_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			_camera.fov = 50.0
			_set_camera(Vector3(1.35, Y + 1.08, 1.21), Vector3(4.8, 0.86, 8.35), 7.55)
		4:
			for x in 3:
				_struct("wall", Vector3i(x, 0, 0), 3, 15, 1, Vector3i(8, 6, 3))
			for z in 2:
				_struct("half_wall", Vector3i(0, 0, z), 2, 9, 1)
			_furniture("picture_large", Vector3(3, 1.30, -1.28), 0, {"picture": 0})
			_furniture("wall_plant", Vector3(0.06, 1.17, -1.14))
			_furniture("window_seat", Vector3(5.88, 0, -0.82))
			_furniture("cushion_table", Vector3(6.78, 0, 4.72), -0.59)
			_furniture("book_ledge", Vector3(6.0, 1.26, -1.21))
			_furniture("round_mirror", Vector3(1.08, 1.18, -1.27))
			_planter(Vector3(7.05, 0, 0.17), 1.04)
			_set_camera(Vector3(3, Y + 0.96, 2.78), Vector3(6.5, 9.1, 11.0), 10.65)
		5, 6, 7:
			_keepsake_room(index - 5)
	for p: Base.Piece in _base.pieces.values():
		_base.room_surfaces.dress(_base, p)
	var label_color := PAPER if index == 3 else INK
	_label(NAMES[index], Vector2(31, 18), 35 if index == 4 else 39, label_color)


## A bedroom with a keepsake shelf full of finds, and the shelf up close.
func _keepsake_room(view: int) -> void:
	_struct("wall", Vector3i.ZERO, 3, 5, 1, Vector3i(12, 3, 2))
	_struct("round_window", Vector3i.RIGHT, 3, 5, 1, Vector3i(12, 3, 2))
	_struct("wall", Vector3i.ZERO, 2, 5, 1, Vector3i(12, 3, 2))
	_struct("half_wall", Vector3i(0, 0, 1), 2, 9, 1)
	_furniture(Keepsakes.KIND, Vector3(0.05, 0, -1.13), 0, {"keep": SHOWN})
	_furniture("bed", Vector3(2.95, 0, -0.25), PI * 0.5)
	_furniture("rug", Vector3(1.5, 0.012, 1.1), 0.12)
	_furniture("picture_small", Vector3(1.2, 1.35, -1.27), 0, {"picture": 1})
	_furniture("wall_plant", Vector3(-1.15, 1.3, -0.25), PI * 0.5)
	_furniture("rocking_chair", Vector3(1.35, 0, 1.25), 2.75)
	_furniture("lamp", Vector3(1.5, 0, -1.05))
	_furniture("table", Vector3(3.3, 0, 1.75), 0.05)
	_tea(Vector3(3.2, 0.79, 1.78))
	_planter(Vector3(4.05, 0, 3.4), 0.8)
	match view:
		1:
			_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			_camera.fov = 38.0
			_set_camera(Vector3(0.05, Y + 0.98, -1.13), Vector3(-0.75, 0.3, 2.75), 4.0)
		2:
			_camera.projection = Camera3D.PROJECTION_PERSPECTIVE
			_camera.fov = 46.0
			_set_camera(Vector3(2.6, Y + 0.6, -0.4), Vector3(0.4, 1.7, 3.9), 4.0)
		_:
			_set_camera(MID, Vector3(7.6, 5.4, 10.4), 7.6)


func _planter(at: Vector3, size: float) -> void:
	var k := MeshKit.new()
	var pos := at + Vector3.UP * Y
	k.blob(pos + Vector3.UP * 0.22 * size, Vector3(0.30, 0.22, 0.29) * size, RoomFurniture.TEAL, 7, 14)
	Homely._hoop(k, pos + Vector3.UP * 0.33 * size, size * 0.235, size * 0.027, RoomFurniture.GOLD)
	for i in 6:
		var t := i * 2.39
		var end := pos + Vector3(cos(t) * 0.36, 0.64 + 0.16 * (i % 3), sin(t) * 0.32) * size
		k.rod(pos + Vector3.UP * 0.30 * size, end, 0.024 * size, 0.016 * size, 7, IVY.darkened(0.20))
		k.blob(end, Vector3(0.145, 0.063, 0.096) * size, IVY.lightened(i * 0.048), 5, 8)
		if i % 2 == 0:
			k.blob(end + Vector3.UP * 0.085 * size, Vector3(0.12, 0.083, 0.10) * size, ROSE.lightened(i * 0.06), 5, 9)
	_base._mesh(_base, k.commit())


func _tea(at: Vector3) -> void:
	var pos := at + Vector3.UP * Y
	var k := MeshKit.new()
	k.blob(pos + Vector3.UP * 0.064, Vector3(0.225, 0.11, 0.16), RoomFurniture.TEAL, 7, 12)
	k.blob(pos + Vector3.UP * 0.16, Vector3(0.132, 0.052, 0.111), RoomFurniture.MILK, 5, 12)
	k.blob(pos + Vector3.UP * 0.205, Vector3.ONE * 0.037, RoomFurniture.GOLD, 4, 8)
	Homely._hoop(k, pos + Vector3(-0.16, 0.102, 0), 0.092, 0.021, RoomFurniture.TEAL, Basis(Vector3.RIGHT, PI * 0.5), 13)
	k.rod(pos + Vector3(0.14, 0.065, 0), pos + Vector3(0.31, 0.172, 0), 0.063, 0.032, 8, RoomFurniture.TEAL)
	for x: float in [-0.39, 0.46]:
		var cup := pos + Vector3(x, 0.04, 0.08)
		k.blob(cup, Vector3(0.101, 0.057, 0.092), ROSE, 6, 10)
		Homely._hoop(k, cup + Vector3.UP * 0.025, 0.082, 0.016, PAPER, Basis.IDENTITY, 11)
	_base._mesh(_base, k.commit())


func _snap(file: String) -> void:
	for i in 7:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	var path := "%s/%s.webp" % [_out, file]
	var error := image.save_webp(path, true, 0.95)
	print("PICTURE  %s (%s)" % [path, error_string(error)])
	if error != OK:
		get_tree().quit(1)


func _benchmark() -> void:
	_space(BACK[4])
	Homely.sky()
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_view.use_occlusion_culling = false
	_view.scaling_3d_mode = Viewport.SCALING_3D_MODE_NEAREST
	_view.scaling_3d_scale = 0.5
	RenderingServer.viewport_set_measure_render_time(_view.get_viewport_rid(), true)
	print("ADAPTER  %s, viewport %v at %.2f scene scale" % [RenderingServer.get_video_adapter_name(), _view.size, _view.scaling_3d_scale])
	for x in 20:
		for z in 15:
			var cell := Vector3i(x, 0, z)
			_struct("floor", cell, 0, 16 + posmod(x + z, 12), 0)
			_struct("wall", cell, 3, posmod(x * 3 + z, 16), 1)
	_set_camera(Vector3(28.5, Y, 21), Vector3(12, 29, 36), 55.0)
	await _times("bare", 120)
	for p: Base.Piece in _base.pieces.values():
		_base.room_surfaces.dress(_base, p)
	print("BATCHES  %d faces in %d groups" % [_base.room_surfaces._places.size(), _base.room_surfaces._batches.size()])
	await _times("papered", 120)
	_base.room_surfaces.hide()
	await _times("bare again", 120)
	_clear()
	await get_tree().process_frame
	get_tree().quit()


func _times(kind: String, frames: int) -> void:
	for i in 25:
		await RenderingServer.frame_post_draw
	var values: Array[float] = []
	var gpu := 0.0
	var last := Time.get_ticks_usec()
	for i in frames:
		await RenderingServer.frame_post_draw
		var now := Time.get_ticks_usec()
		values.append((now - last) * 0.001)
		last = now
		gpu += RenderingServer.viewport_get_measured_render_time_gpu(_view.get_viewport_rid())
	values.sort()
	var draws := RenderingServer.viewport_get_render_info(_view.get_viewport_rid(), RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,
		RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
	print("BENCH  %s, median %.2f ms, p95 %.2f ms, render %.2f ms, %d draws" %
		[kind, values[frames / 2], values[floori(frames * 0.95)], gpu / frames, draws])
