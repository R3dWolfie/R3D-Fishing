extends Node3D
## Close views of the animals and their homes under the same shaders as the game.

var base := Base.new()
var scene: Node3D
var camera := Camera3D.new()
var color := Environment.new()
var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var mesh_id := 0


func _ready() -> void:
	var out := ""
	var only := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if out.is_empty():
		get_tree().quit(1)
		return
	get_window().content_scale_size = Vector2i(900, 600)
	add_child(base)
	base.set_process(false)
	base.set_physics_process(false)
	base.animals.set_process(false)
	base.animals.set_physics_process(false)
	var light := WorldEnvironment.new()
	light.environment = color
	add_child(light)
	color.background_mode = Environment.BG_COLOR
	color.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	color.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	color.glow_enabled = true
	color.glow_intensity = 0.18
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 18.0
	sun.rotation_degrees = Vector3(-47, -44, 0)
	fill.rotation_degrees = Vector3(-32, 124, 0)
	add_child(sun)
	add_child(fill)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.far = 45.0
	add_child(camera)
	var names := ["ducks", "otter", "otter-pebble", "bees", "wax-lights"]
	for key: String in names:
		if not only.is_empty() and not key in only.split(","):
			continue
		scene = Node3D.new()
		add_child(scene)
		_set_scene(key)
		for i in 8:
			await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var path := "%s/%s.webp" % [out, key]
		var error := picture.save_webp(path, true, 0.94)
		print("PICTURE  %s (%s)" % [path, error_string(error)])
		if error != OK:
			get_tree().quit(1)
			return
		scene.queue_free()
		await get_tree().process_frame
	get_tree().quit()


func _set_scene(key: String) -> void:
	var dusk := key == "wax-lights"
	Clock.now = Clock.DAY * (0.736 if dusk else 0.30) + {"ducks": 0.64, "otter": 7.49, "otter-pebble": 8.81, "bees": 4.97, "wax-lights": 12.83}[key]
	Homely.sky()
	RenderingServer.global_shader_parameter_set("daylight", 0.4 if dusk else 1.0)
	RenderingServer.global_shader_parameter_set("wave_time", Clock.now)
	color.background_color = Color("696d91") if dusk else Color("b4d9cf")
	color.ambient_light_color = Color("9d9dbf") if dusk else Color("e7e8d2")
	color.ambient_light_energy = 0.36 if dusk else 0.43
	sun.light_color = Color("f7ac86") if dusk else Color("ffe1bb")
	sun.light_energy = 0.35 if dusk else 1.05
	fill.light_color = Color("9fa8db") if dusk else Color("b3d9d3")
	fill.light_energy = 0.32 if dusk else 0.29
	_floor(key)
	match key:
		"ducks": _ducks()
		"otter", "otter-pebble": _otter(key == "otter-pebble")
		"bees": _bees()
		"wax-lights": _wax()


func _mesh(make: Callable, at := Vector3.ZERO) -> MeshInstance3D:
	var k := MeshKit.new()
	make.call(k)
	var model := base._mesh(scene, k.commit())
	model.position = at
	return model


func _home(kind: String, at: Vector3, turn := 0.0) -> Base.Piece:
	var p := Base.Piece.new()
	mesh_id += 1
	p.id = mesh_id
	p.pos = at
	p.yaw = turn
	p.kind = kind
	p.data = AnimalHome.fresh(kind)
	p.node = Node3D.new()
	p.node.position = at
	p.node.rotation.y = turn
	scene.add_child(p.node)
	var body := StaticBody3D.new()
	p.node.add_child(body)
	AnimalView.furnish(base, p, p.node, body)
	AnimalView.dress(p)
	return p


func _creature(home: Base.Piece, at: Vector3, turn: float, seed: int, mode: int, chick := false) -> void:
	var pet := AnimalHome.pet(AnimalHome.day() - (0.22 if chick else 3.0), seed)
	var figure := AnimalView.actor(home, pet)
	scene.add_child(figure)
	var size: float = figure.get_meta("scale")
	var facing := Basis(Vector3.UP, turn)
	if mode in [AnimalMotion.Mode.FLOAT, AnimalMotion.Mode.SHELL]:
		facing *= Basis(Vector3.FORWARD, PI - 0.11)
	figure.global_transform = Transform3D(facing.scaled(Vector3.ONE * size), at)
	AnimalView.posture(figure, seed, mode)


func _look(at: Vector3, distance: Vector3, wide: float) -> void:
	camera.size = wide
	camera.position = at + distance
	camera.look_at(at)
	camera.make_current()


func _floor(key: String) -> void:
	var dusk := key == "wax-lights"
	if dusk:
		_water_floor()
		return
	_mesh(func(k: MeshKit) -> void:
		for i in 8:
			var a := TAU * i / 8.0
			k.blob(Vector3(cos(a) * 1.9, -0.34, sin(a) * 1.4), Vector3(2.83, 0.34, 2.38), Color("9ca779").lightened((i % 4) * 0.018), 6, 20)
		k.blob(Vector3(0, -0.35, 0), Vector3(5.0, 0.32, 4.33), Color("a6ac7b"), 8, 22)
		k.blob(Vector3(0, -0.89, 0), Vector3(7.9, 0.78, 7.1), Color("c4ab7e"), 7, 27)
	)
	_mesh(func(k: MeshKit) -> void:
		k.box(Vector3(0, -1.35, 0), Vector3(36, 0.10, 36), Color("c7d6ae"))
		for i in 39:
			var a := i * 2.399
			var at := Vector3(cos(a) * (2.15 + 0.09 * (i % 13)), -0.022, sin(a) * (1.80 + 0.12 * (i % 13)))
			_tuft(k, at, 0.38 + 0.041 * (i % 7), i)
		for i in 19:
			var a := i * 2.39
			var at := Vector3(cos(a) * (1.64 + float(i % 8) * 0.18), 0.018, 0.82 + sin(a) * (1.30 + float(i % 4) * 0.16))
			k.blob(at, Vector3(0.067 + 0.016 * (i % 4), 0.038, 0.063), Color("d3c098").lightened(0.05 * (i % 4)), 4, 8)
	)


func _water_floor() -> void:
	_mesh(func(k: MeshKit) -> void:
		k.box(Vector3(0, -4, 2), Vector3(35, 1, 35), Color("205966"))
		for i in 8:
			var at := Vector3(-3.9 + i * 1.06, -0.28, 1.56 + 0.27 * sin(i * 1.7))
			k.blob(at, Vector3(1.48, 0.44, 2.48), Color("6f7972").lightened((i % 3) * 0.035), 7, 20)
	)
	var water := PlaneMesh.new()
	water.size = Vector2.ONE * 30
	water.subdivide_width = 90
	water.subdivide_depth = 90
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/water.gdshader")
	mat.set_shader_parameter("shallow", Color("438c96"))
	mat.set_shader_parameter("deep", Color("243759"))
	mat.set_shader_parameter("foam", Color("a9c2b8"))
	mat.set_shader_parameter("dry", ImageTexture.create_from_image(Image.create_empty(336, 336, false, Image.FORMAT_R8)))
	var plane := base._mesh(scene, water, mat)
	plane.position.y = -0.11


static func _tuft(k: MeshKit, at: Vector3, size: float, seed: int) -> void:
	for i in 6:
		var a := seed * 2.39 + i * TAU / 6.0
		var leaf := Vector3(cos(a), 0, sin(a))
		var from := at + leaf * size * 0.13
		var to := from + leaf * size * (0.25 + 0.04 * (i % 3)) + Vector3.UP * size * (0.47 + 0.08 * (i % 5))
		var green := Color("7d985c").lightened(0.051 * ((i + seed) % 5))
		var edge := Vector3(-leaf.z, 0, leaf.x) * size * (0.06 + (i % 3) * 0.029)
		var mid := from.lerp(to, 0.53) + Vector3.UP * size * 0.11
		k.fin(from, mid + edge, to, green)
		k.fin(from, to, mid - edge, green.darkened(0.10))


func _ducks() -> void:
	var p := _home("duck_house", Vector3(-0.88, 0.034, -0.70), -0.08)
	p.data.eggs = 3
	AnimalView.dress(p)
	var pond := base._mesh(scene, Homely.sample("frog_pond"))
	pond.position = Vector3(1.58, 0, -0.46)
	_creature(p, Vector3(1.35, 0.075, -0.22), -0.72, 2, AnimalMotion.Mode.POND)
	_creature(p, Vector3(1.72, 0.104, 0.35), -0.78, 4, AnimalMotion.Mode.POND, true)
	_creature(p, Vector3(0.73, 0.043, 1.43), 0.48, 0, AnimalMotion.Mode.WAIT)
	_creature(p, Vector3(0.14, 0.043, 1.24), 0.70, 3, AnimalMotion.Mode.WALK, true)
	_creature(p, Vector3(-0.38, 0.040, 1.01), 0.69, 15, AnimalMotion.Mode.WALK, true)
	_creature(p, Vector3(-0.61, 0.28, 0.11), 0.65, 5, AnimalMotion.Mode.WAIT)
	_mesh(func(k: MeshKit) -> void:
		for i in 10:
			var at := Vector3(sin(i * 2.22) * 0.34, 0, cos(i * 2.22) * 0.37)
			Plants.flower(k, "daisy" if i % 3 else "poppy", at, 0.66 + (i % 4) * 0.095, i)
	, Vector3(-2.0, 0.0, 0.59))
	_look(Vector3(0.0, 0.61, 0.25), Vector3(3.0, 3.2, 7.5), 4.42)


func _otter(pebble: bool) -> void:
	var p := _home("otter_den", Vector3.ZERO, -0.07)
	p.data.gift = "mussel"
	AnimalView.dress(p)
	if pebble:
		_creature(p, Vector3(0.79, 0.381, 0.45), 0.42, 47, AnimalMotion.Mode.PEBBLE)
	else:
		_creature(p, Vector3(0.04, 0.542, 0.60), 0.69, 47, AnimalMotion.Mode.SHELL)
	_mesh(func(k: MeshKit) -> void:
		for i in 11:
			var a := i * 2.39
			var at := Vector3(cos(a) * (0.31 + 0.07 * i), 0, sin(a) * (0.32 + 0.05 * i))
			_tuft(k, at, 0.41 + 0.033 * i, i)
			if i % 2 == 0:
				Plants.flower(k, "bluebell", at, 0.63, a)
	, Vector3(-1.55, 0, -0.51))
	if pebble:
		_look(Vector3(0.44, 0.60, 0.31), Vector3(3.6, 2.25, 6.10), 2.72)
	else:
		_look(Vector3(0.0, 0.49, 0.15), Vector3(1.8, 3.75, 6.4), 3.31)


func _bees() -> void:
	var p := _home("bee_hive", Vector3(-0.44, 0.02, -0.43), -0.17)
	var flowers := PackedVector3Array()
	_mesh(func(k: MeshKit) -> void:
		for i in 44:
			var a := i * 2.39
			var x := (0.58 + 0.032 * i) * cos(a)
			var z := (0.51 + 0.024 * i) * sin(a)
			var at := Vector3(1.20 + x, 0.043, 0.32 + z)
			var crop := Items.FLOWERS[(i * 5 + i / 5) % Items.FLOWERS.size()] as String
			var size := 0.74 + (i % 6) * 0.10
			Plants.flower(k, crop, at, size, a)
			if i % 6 == 0:
				flowers.append(at + Vector3.UP * 0.36 * size)
	)
	p.data.flowers = flowers
	p.data.combs = [0, 1, 2]
	AnimalView.dress(p)
	AnimalView.swarm(p, true, Clock.now, null)
	var smoker := base._mesh(scene, Items.mesh_of("smoke_pot"))
	smoker.position = Vector3(-1.38, 0.16, 0.39)
	smoker.scale = Vector3.ONE * 0.51
	smoker.rotate_y(0.72)
	_look(Vector3(0.28, 0.82, 0.30), Vector3(2.6, 2.7, 7.5), 3.58)


func _wax() -> void:
	_mesh(func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0, 0), Vector3(1.54, 0.166, 0.96), Color("898a79"), 6, 16)
		k.blob(Vector3(-0.7, 0.08, 0.10), Vector3(0.68, 0.15, 0.79), Color("a0a187"), 6, 14)
		for i in 9:
			var a := i * TAU / 9.0
			_tuft(k, Vector3(cos(a), 0, sin(a) * 0.67), 0.48, i)
	, Vector3(-0.72, 0.016, 3.38))
	_home("wax_lantern", Vector3(-1.42, 0.231, 3.48), 0.12)
	for i in 3:
		_home("wax_lily", Vector3(-0.08 + i * 0.82, -0.11, 4.48 + sin(i * 1.2) * 0.29), i * 0.34)
	_look(Vector3(0.06, 0.10, 4.03), Vector3(-0.72, 3.3, 6.4), 3.43)
