extends Control
## The spark pieces on little workshop stages, by day and at night.

const PAGES := [
	["hand_crank", "sunflower_panel", "tide_wheel", "turbine", SAILS, "spark_jar"],
	["wire_post", "power_cable", "shell_lamp", "petal_lamp", "power_switch", "dusk_sensor"],
]
const SAILS := "turbine with sails"        # the same piece in its other look

class Tile:
	var holder: VBoxContainer
	var viewport: SubViewport
	var base: Base
	var room: Environment
	var key: DirectionalLight3D
	var fill: DirectionalLight3D
	var name_tag: Label
	var piece: Base.Piece

var background := ColorRect.new()
var gallery := GridContainer.new()
var tiles: Array[Tile] = []


func _ready() -> void:
	var out := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	if out.is_empty():
		get_tree().quit(1)
		return
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(gallery)
	gallery.columns = 3
	gallery.position = Vector2(36, 32)
	gallery.add_theme_constant_override("h_separation", 22)
	gallery.add_theme_constant_override("v_separation", 20)
	for page in PAGES.size():
		_set_page(PAGES[page])
		for night: bool in [false, true]:
			_lighting(night)
			for i in 4:
				await RenderingServer.frame_post_draw
			var image := get_viewport().get_texture().get_image()
			var at := "%s/power-%d-%s.webp" % [out, page + 1, "night" if night else "day"]
			var err := image.save_webp(at, true, 0.91)
			print("PICTURE  %s (%s)" % [at, error_string(err)])
			if err != OK:
				get_tree().quit(1)
				return
	get_tree().quit()


func _set_page(kinds: Array) -> void:
	for tile: Tile in tiles:
		gallery.remove_child(tile.holder)
		tile.holder.queue_free()
	tiles.clear()
	var screen := Vector2i(get_viewport().get_visible_rect().size)
	var render := Vector2i((screen.x - 116) / 3, (screen.y - 84) / 2 - 43)
	for i in kinds.size():
		var tile := _tile(kinds[i], render)
		tiles.append(tile)
		_plinth(tile.base, tile.piece.kind)
		_show(tile.base, tile.piece)


func _tile(kind: String, render: Vector2i) -> Tile:
	var sails := kind == SAILS
	kind = "turbine" if sails else kind
	var tile := Tile.new()
	tile.holder = VBoxContainer.new()
	tile.holder.add_theme_constant_override("separation", 2)
	gallery.add_child(tile.holder)
	var frame := SubViewportContainer.new()
	frame.custom_minimum_size = Vector2(render)
	tile.holder.add_child(frame)
	tile.viewport = SubViewport.new()
	tile.viewport.size = render
	tile.viewport.own_world_3d = true
	tile.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	tile.viewport.msaa_3d = Viewport.MSAA_2X
	frame.add_child(tile.viewport)
	tile.name_tag = Label.new()
	tile.name_tag.text = Pieces.LIST[kind].name + (" with sails" if sails else "")
	tile.name_tag.add_theme_font_override("font", UiKit.FONT)
	tile.name_tag.add_theme_font_size_override("font_size", 34)
	tile.name_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.holder.add_child(tile.name_tag)

	tile.base = Base.new()
	tile.viewport.add_child(tile.base)
	tile.base.set_process(false)
	tile.base.set_physics_process(false)
	tile.base.power.set_process(false)
	var experience := WorldEnvironment.new()
	tile.room = Environment.new()
	tile.room.background_mode = Environment.BG_COLOR
	tile.room.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	tile.room.glow_enabled = true
	tile.room.glow_intensity = 0.40
	experience.environment = tile.room
	tile.viewport.add_child(experience)
	tile.key = DirectionalLight3D.new()
	tile.key.rotation_degrees = Vector3(-48, -32, 0)
	tile.key.shadow_enabled = true
	tile.viewport.add_child(tile.key)
	tile.fill = DirectionalLight3D.new()
	tile.fill.rotation_degrees = Vector3(-26, 122, 0)
	tile.viewport.add_child(tile.fill)

	var size: Vector3 = Pieces.LIST[kind].get("size", Vector3(1, 1, 1))
	var model_height := 3.9 if sails else 5.7 if kind == "turbine" else maxf(size.y, 0.65)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = maxf(2.42, model_height * 1.05 + 0.74)
	if kind in ["wire_post", "string_lights", "aquarium"]:
		camera.size *= 1.12
	var focus := Vector3.UP * maxf(0.2, model_height * 0.42)
	camera.position = focus + Vector3(0, 4.6, 10)
	tile.viewport.add_child(camera)
	camera.look_at(focus)
	camera.make_current()

	tile.piece = Base.Piece.new()
	tile.piece.id = 1
	tile.piece.kind = kind
	tile.piece.yaw = {"music_box": 0.86, "hand_crank": 0.76, "turbine": 2.68, "wire_post": 0.0}.get(kind, -0.34) if not sails else -0.34
	tile.piece.data = {"sails": sails}
	tile.piece.node = Node3D.new()
	tile.piece.node.rotation.y = tile.piece.yaw
	tile.base.add_child(tile.piece.node)
	return tile


func _plinth(base: Base, kind: String) -> void:
	var k := MeshKit.new()
	var size: Vector3 = Pieces.LIST[kind].get("size", Vector3(1.3, 0.4, 0.8))
	var radius := maxf(0.76, maxf(size.x, size.z) * 0.57)
	if kind == "wire_post":
		radius = 1.55
	var color := Color("a36f54")
	k.rod(Vector3.DOWN * 0.19, Vector3.DOWN * 0.135, radius * 0.92, radius, 14, color.darkened(0.22))
	k.rod(Vector3.DOWN * 0.135, Vector3.DOWN * 0.03, radius, radius, 14, color)
	k.rod(Vector3.DOWN * 0.03, Vector3.ZERO, radius, radius * 0.965, 14, color.lightened(0.18))
	if kind == "tide_wheel":
		k.rod(Vector3.UP * 0.009, Vector3.UP * 0.025, radius * 0.88, radius * 0.88, 14, Color("64abb4"))
		for j in 6:
			var a := j * TAU / 6.0
			k.blob(Vector3(cos(a) * radius * 0.74, 0.074, sin(a) * radius * 0.74), Vector3(0.13, 0.06, 0.14), Color("688f91"), 4, 7)
	else:
		for j in 5:
			var x := (j - 2) * radius * 0.31
			var end := sqrt(pow(radius * 0.91, 2.0) - x * x)
			k.rod(Vector3(x, 0.002, -end), Vector3(x, 0.002, end), 0.007, 0.007, 5, color.darkened(0.14))
	base._mesh(base, k.commit())


func _show(base: Base, p: Base.Piece) -> void:
	match p.kind:
		"wire_post":
			p.pos = Vector3(-1.04, 0, 0.24)
			p.node.position = p.pos
			var other := Base.Piece.new()
			other.id = 2
			other.kind = "wire_post"
			other.pos = Vector3(1.04, 0, -0.24)
			base._mesh(p.node, Pieces.plain(p.kind))
			var to := base._mesh(p.node, Pieces.plain(p.kind))
			to.global_position = other.pos
			base.power.devices = {p.id: p, other.id: other}
			base.power.wires = {Power.pair(p.id, other.id): 0}
			base.power._draw_wires()
		"power_cable":
			var cable := base._mesh(p.node, Pieces.sample(p.kind))
			cable.position = Vector3(-0.47, 0.005, 0)
			cable.scale = Vector3.ONE * 1.55
		"aquarium":
			var data := Cute.fresh_tank()
			data.w = 1.7
			data.h = 0.94
			data.d = 1.0
			data.plants = [0, 1, 4]
			data.decor = [1, 3]
			base._mesh(p.node, Cute.tank_solid(data))
			base._mesh(p.node, Cute.tank_glass(data), base._tank_glass)
			p.parts["water"] = base._glow(p.node, Vector3(0, 1.28, 0), Color("bfeaff"), 4.0, 0.7)
			_fish(base, p, 1)
			_fish(base, p, 0, Vector3(-0.40, 0.68, -0.19), 0.34)
		"tank", "turbine":
			base._mesh(p.node, Pieces.plain("sail_wheel" if p.data.sails else p.kind))
			base._furnish(p, p.node)
			PowerLooks.furnish(base, p, p.node)
			if p.kind == "tank":
				_fish(base, p, 4)
		_:
			base._mesh(p.node, Pieces.plain(p.kind))
			PowerLooks.furnish(base, p, p.node)


func _fish(base: Base, p: Base.Piece, kind: int, at := Vector3(0.10, 0.88, 0.15), length := 0.65) -> void:
	var mesh := FishMesh.get_mesh(kind)
	var fish := base._mesh(p.node, mesh)
	var size := mesh.get_aabb().size
	fish.scale = Vector3.ONE * length / maxf(size.x, maxf(size.y, size.z))
	fish.position = at
	fish.rotation.y = -0.35


func _lighting(night: bool) -> void:
	background.color = Color("20273c") if night else Color("f5e7cd")
	Clock.now = Clock.DAY * (0.86 if night else 0.32)
	PowerLooks.sky(1.16 if night else 0.38, Clock.sun(), Clock.part())
	for tile: Tile in tiles:
		tile.room.background_color = Color("303750") if night else Color("dfd0b4")
		tile.room.ambient_light_color = Color("9aabd6") if night else Color("fff1d5")
		tile.room.ambient_light_energy = 0.67 if night else 0.68
		tile.key.light_color = Color("aabcf5") if night else Color("fff0dc")
		tile.key.light_energy = 0.47 if night else 0.94
		tile.fill.light_color = Color("e0a7ad") if night else Color("c3eef0")
		tile.fill.light_energy = 0.32 if night else 0.30
		var p := tile.piece
		var amount := (64 if night else 92) if p.kind == "spark_bank" else (80 if night else 38)
		PowerLooks.reading(p, Vector4i(56, 100 if night else 68, amount, 0), 0.0)
		tile.name_tag.add_theme_color_override("font_color", Color("fff0cb") if night else Color("594032"))
		if p.kind == "wire_post":
			tile.base.power._set_flow(Vector2i(1, 2), 86 if night else 38)
		tile.viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
