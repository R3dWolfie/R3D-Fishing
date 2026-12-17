extends Node3D
## tools/shots.sh docs/stations making

const EXAMPLES := [
	["campfire", "grilled_fish"], ["campfire", "baked_potato"], ["campfire", "glowcap_skewer"],
	["campfire", "fish_stew"], ["campfire", "eel_noodles"], ["campfire", "grump_chili"],
	["campfire", "lantern_soup"], ["campfire", "pumpkin_pie"],
	["kiln", "copper"], ["kiln", "glass"], ["sunfurnace", "glass"], ["sunfurnace", "copper"],
	["sawbench", "plank"], ["solder_bench", "circuit"], ["winder", "filament"],
	["printer", "vase"], ["cnc", "chair"], ["lathe", "candle"], ["sewing", "charm_otter"],
]
const PHASES := ["start", "middle", "done"]

var base := Base.new()
var camera := Camera3D.new()
var room := Environment.new()


func _ready() -> void:
	var out := ""
	var only := PackedStringArray()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	if out.is_empty():
		get_tree().quit(1)
		return
	add_child(base)
	base.set_process(false)
	base.set_physics_process(false)
	base.power.set_process(false)
	_stage()
	var shots := 0
	for example: Array in EXAMPLES:
		var kind: String = example[0]
		var item: String = example[1]
		var tag := kind + "-" + item
		if not only.is_empty() and not (kind in only or tag in only):
			continue
		var p := _piece(kind)
		var i := _recipe(kind, item)
		var r: Dictionary = Items.RECIPES[i]
		for frame in PHASES.size():
			var finished := frame == 2
			var done := [0.0, 0.62, 1.0][frame] as float
			Clock.now = 143.3 + frame * 2.29
			if item in ["grilled_fish", "glowcap_skewer"]:
				Clock.now = 144.55 + frame * 0.94
			elif kind == "cnc" and frame == 1:
				Clock.now = 147.7
			RenderingServer.global_shader_parameter_set("wave_time", Clock.now)
			p.data = _state(kind, i, done, finished)
			_fire(p, finished)
			base._making.sync(p)
			var station: Making.Station = base._making.stations[p.id]
			if finished and kind in Making.SMELTERS:
				station.cast_at -= Vector2.ONE * 1.4
			base._making.render(station, {} if finished else r, done, not finished, Clock.now)
			await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			var path := "%s/%s-%s.webp" % [out, tag, PHASES[frame]]
			var error := get_viewport().get_texture().get_image().save_webp(path, true, 0.94)
			if error != OK:
				push_error("Couldn't write %s (%s)" % [path, error_string(error)])
				get_tree().quit(1)
				return
			print("PICTURE  ", path)
			shots += 1
		base._making.forget(p.id)
		p.node.hide()
		p.node.queue_free()
	print("PICTURES  ", shots)
	get_tree().quit()


func _stage() -> void:
	var env := WorldEnvironment.new()
	room.background_mode = Environment.BG_COLOR
	room.background_color = Color("cbb1a6")
	room.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	room.ambient_light_color = Color("fff0dd")
	room.ambient_light_energy = 0.52
	room.glow_enabled = true
	room.glow_intensity = 0.28
	room.glow_bloom = 0.06
	env.environment = room
	add_child(env)
	_light(Vector3(-48, -33, 0), Color("fff2d8"), 0.71, true)
	_light(Vector3(-27, 148, 0), Color("d2ddff"), 0.44, false)
	_light(Vector3(-18, 72, 0), Color("fff0e3"), 0.19, false)

	var k := MeshKit.new()
	k.box(Vector3(0, -0.25, 0), Vector3(45.0, 0.2, 45.0), Color("b99b98"))
	k.rod(Vector3.DOWN * 0.16, Vector3.DOWN * 0.06, 1.46, 1.49, 24, Color("8e614e"))
	k.rod(Vector3.DOWN * 0.06, Vector3.ZERO, 1.49, 1.45, 24, Color("c69370"))
	for i in range(-3, 4):
		var z := i * 0.38 + 0.19
		var x := sqrt(1.438 * 1.438 - z * z)
		k.rod(Vector3(-x, 0.002, z), Vector3(x, 0.002, z), 0.008, 0.008, 5, Color("a4775d"))
	for i in 11:
		var x := sin(i * 2.45) * 1.13
		var z := cos(i * 2.45) * 0.97
		k.rod(Vector3(x, 0.002, z), Vector3(x * 0.64, 0.002, z + 0.022), 0.004, 0.003, 4, Color("b18467"))
	base._mesh(self, k.commit())
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	add_child(camera)
	camera.make_current()
	get_viewport().msaa_3d = Viewport.MSAA_4X


func _light(turn: Vector3, color: Color, energy: float, shadows: bool) -> void:
	var light := DirectionalLight3D.new()
	light.light_color = color
	light.light_energy = energy
	light.rotation_degrees = turn
	light.shadow_enabled = shadows
	add_child(light)


func _piece(kind: String) -> Base.Piece:
	var p := Base.Piece.new()
	p.id = 1
	p.kind = kind
	p.node = Node3D.new()
	base.add_child(p.node)
	base._mesh(p.node, Pieces.plain(kind))
	base._furnish(p, p.node)
	var aim := Vector3(0.0, 0.74, 0.05)
	var eye := Vector3(2.25, 2.82, 4.3)
	camera.size = 2.26
	match kind:
		"campfire":
			aim = Vector3(0, 0.33, 0.20)
			eye = Vector3(1.15, 3.23, 4.5)
			camera.size = 1.90
		"kiln":
			aim = Vector3(0.06, 0.87, 0.13)
			eye = Vector3(1.13, 1.97, 4.55)
			camera.size = 2.30
		"sunfurnace":
			aim = Vector3(0, 0.95, 0.10)
			eye = Vector3(1.35, 2.50, 4.55)
			camera.size = 2.60
			aim.y = 1.09
		"printer":
			aim.y = 0.93
			camera.size = 2.32
		"winder":
			eye = Vector3(3.0, 2.25, 3.65)
		"cnc", "sawbench", "lathe":
			camera.size = 2.33
	camera.position = eye
	camera.look_at(aim)
	return p


func _fire(p: Base.Piece, finished: bool) -> void:
	if p.kind in ["campfire", "kiln"]:
		p.parts.fire.visible = not finished or p.kind == "campfire"
		p.parts.fire.scale = Vector3(0.80, 0.6, 0.80) if p.kind == "kiln" else Vector3.ONE
		p.parts.light.visible = p.parts.fire.visible
		p.parts.light.light_energy = 0.76 if not finished else 0.30


func _state(kind: String, index: int, done: float, finished: bool) -> Dictionary:
	var r: Dictionary = Items.RECIPES[index]
	if finished:
		var output := {}
		output[r.gives] = int(r.get("count", 1)) * (3 if kind in ["campfire", "kiln", "sunfurnace"] else 1)
		if kind == "campfire":
			output["fish_stew" if r.gives != "fish_stew" else "grilled_fish"] = 2
		return {"out": output}
	var queue := [index]
	if kind == "campfire":
		queue.append_array([_recipe(kind, "glowcap_skewer"), _recipe(kind, "baked_potato")])
	return {"queue": queue.map(func(i: int) -> String: return StationJobs.id_of(Items.RECIPES[i])), "left": r.seconds * (1.0 - done)}


func _recipe(kind: String, item: String) -> int:
	for i in Items.RECIPES.size():
		if Items.RECIPES[i].at == kind and Items.RECIPES[i].gives == item:
			return i
	return -1
