extends Node
## Sets the same meshes, water, paws and animation that appear in the game.

const VIEWS := ["manta", "turtle", "stingray", "duck", "otter", "aquarium", "tank", "petting", "return"]
const ROSE := Color("e9a37e")
const SEA := Color("488e98")

var camera := Camera3D.new()
var set: Node3D
var shell := Environment.new()
var key_light := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var _paws := Paws.new()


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
	var scene := Node3D.new()
	add_child(scene)
	var light := WorldEnvironment.new()
	light.environment = shell
	scene.add_child(light)
	shell.background_mode = Environment.BG_COLOR
	shell.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	shell.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	shell.fog_enabled = true
	shell.fog_depth_begin = 7.0
	shell.fog_depth_end = 24.0
	shell.fog_mode = Environment.FOG_MODE_DEPTH
	shell.fog_density = 0.79
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 28.0
	scene.add_child(key_light)
	scene.add_child(fill)
	scene.add_child(camera)
	camera.far = 48
	camera.make_current()
	camera.add_child(_paws)
	var outfit := Wardrobe.plain()
	outfit.wear["top"] = ["fish_sweater", 14]
	outfit.wear["hands"] = ["paw_gloves", 11]
	_paws.dress(outfit)
	for shot: String in VIEWS:
		if not only.is_empty() and not shot in only.split(","):
			continue
		set = Node3D.new()
		scene.add_child(set)
		_setup(shot)
		for i in 9:
			await RenderingServer.frame_post_draw
		var path := out.path_join(shot + ".webp")
		var picture := get_viewport().get_texture().get_image()
		var result := picture.save_webp(path, true, 0.92)
		print("PICTURE  %s (%s)" % [path, error_string(result)])
		if result != OK:
			get_tree().quit(1)
			return
		set.queue_free()
		await get_tree().process_frame
	scene.queue_free()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_tree().quit()


func _setup(shot: String) -> void:
	var under := shot in ["manta", "turtle", "stingray", "return"]
	var indoors := shot in ["aquarium", "tank"]
	Clock.now = 134.3 + VIEWS.find(shot) * 8.7
	Homely.sky()
	RenderingServer.global_shader_parameter_set("wave_time", Clock.now)
	RenderingServer.global_shader_parameter_set("daylight", 0.95)
	shell.background_color = Color("3d7292") if under else (Color("c69a76") if indoors else Color("8eb8ae"))
	shell.fog_light_color = shell.background_color
	shell.ambient_light_color = Color("bcdac9") if under else Color("ffecd6")
	shell.ambient_light_energy = 0.42
	key_light.rotation_degrees = Vector3(-51.0, -24.0, 0.0)
	key_light.light_color = Color("fff0cb")
	key_light.light_energy = 1.11 if under else 1.19
	fill.rotation_degrees = Vector3(-22, 137, 0)
	fill.light_energy = 0.37
	fill.light_color = Color("b9eee4") if under else Color("e9e5ff")
	_paws.hide()
	if under:
		_water_garden(shot)
		_sea(shot)
	elif indoors:
		_room()
		_display(shot == "tank")
	else:
		_bank()
		_land(shot)


func _mesh(mesh: Mesh, at := Vector3.ZERO, mat: Material = null) -> MeshInstance3D:
	var view := MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = mat if mat != null else Scenery.material()
	view.position = at
	set.add_child(view)
	return view


func _view(look: Vector3, offset: Vector3, size: float) -> void:
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = size
	camera.position = look + offset
	camera.look_at(look)


func _water_garden(shot: String) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 571 + VIEWS.find(shot)
	var k := MeshKit.new()
	var sand := Color("a6a785").lerp(Color("669d98"), 0.24)
	var base_y := -0.57 if shot == "stingray" else -2.2
	k.box(Vector3(0, base_y - 0.30, 0), Vector3(70, 0.2, 70), sand.darkened(0.11))
	for i in 24:
		var at := Vector3(rng.randf_range(-13.0, 13.0), base_y - 0.24, rng.randf_range(-17.0, 13.0))
		k.blob(at, Vector3(rng.randf_range(1.1, 3.8), rng.randf_range(0.15, 0.46), rng.randf_range(0.8, 2.6)),
			sand.lightened(rng.randf_range(-0.15, 0.16)), 5, 12)
		if i % 3 == 0:
			var tall := rng.randf_range(0.5, 1.9)
			var stone := Color("698487")
			k.blob(at + Vector3.UP * 0.24, Vector3(0.7, 0.6, 0.58) * tall, stone, 6, 11)
		for j in 7:
			var plant := at + Vector3(rng.randf_range(-1.25, 1.25), 0.21, rng.randf_range(-0.80, 0.80))
			_leaf(k, plant, rng.randf_range(0.22, 1.65), i + j, true)
	# A warm branch and a bed of little anemones frame the ray without covering it.
	for side: float in [-1.0, 1.0]:
		var pos_ := Vector3(side * (2.68 if shot != "manta" else 4.75), base_y, 0.62 + side * 0.21)
		for i in 8:
			var a := i * 2.39
			Cute._water_plant(k, 3, pos_ + Vector3(cos(a) * 0.37, 0, sin(a) * 0.49), 0.95, i)
	_mesh(k.commit())
	var motes := MeshKit.new()
	for i in 46:
		var at := Vector3(rng.randf_range(-9.0, 9.0), rng.randf_range(base_y + 0.2, 4.5), rng.randf_range(-11.0, 5.0))
		motes.blob(at, Vector3.ONE * rng.randf_range(0.011, 0.031), MeshKit.glow(Color("caeac8"), 0.23), 3, 5)
	_mesh(motes.commit(), Vector3.ZERO, Sealife.skin())


static func _leaf(k: MeshKit, at: Vector3, height: float, index: int, wet: bool) -> void:
	var color := Color("568e71") if wet else Color("779751")
	var a := index * 2.39996
	var swing := Vector3(cos(a), 0.0, sin(a)) * height * 0.30
	for i in 4:
		var b := i * TAU / 4.0
		var curl := swing.rotated(Vector3.UP, b) * (0.72 + 0.13 * i)
		var tip := at + curl + Vector3.UP * height * (0.72 + i * 0.07)
		var along := at.lerp(tip, 0.56) - curl * 0.43
		var blade := curl.cross(Vector3.UP) * 0.30
		k.fin(at, along + blade, tip, color.lightened(0.045 * i))
		k.fin(at, tip, along - blade, color.darkened(0.06 * i))


func _sea(shot: String) -> void:
	var manta := shot in ["manta", "return"]
	var sting := shot == "stingray"
	var kind := "manta" if manta else ("stingray" if sting else "turtle")
	var data := {"kind": kind, "span": 6.4 if shot == "manta" else (2.85 if sting else 4.15),
		"look_seed": 3630582 if sting else 41855, "body": 2 if sting else (1 if manta else 0), "lights": 1}
	var look: RayLook = RayLook.saved(data) if kind != "turtle" else null
	var model: MeshInstance3D
	if look == null:
		model = _mesh(Sealife.mesh_of("turtle", 0, 1), Vector3(0, 0.12, 0.07), Sealife.skin())
		model.scale = Vector3.ONE * 2.2
		model.set_instance_shader_parameter("swim_phase", 1.52)
		model.set_instance_shader_parameter("flap", 0.41)
		model.set_instance_shader_parameter("swim_amount", 0.0)
		model.set_instance_shader_parameter("pet_turtle", true)
		model.set_instance_shader_parameter("pet_blink", 0.86)
	else:
		model = _mesh(null, Vector3(0, 0.13, 0.07))
		look.apply(model)
		model.set_instance_shader_parameter("pet_ripple", 0.85 if sting else 0.52)
	model.rotation = Vector3(-0.09 if manta else -0.03, PI + (0.45 if manta else -0.52), 0.07 if sting else -0.17)
	var fit := PetLooks.sea_hat(kind, look)
	var hat: String = {"manta": "pet_wizard", "turtle": "pet_propeller", "stingray": "pet_sleep", "return": "pet_pirate"}[shot]
	PetHats.put(model, hat, fit.origin, fit.basis.x.length())
	if shot == "return":
		var fake := {"start": Clock.now - 104.0, "time": 106.0, "gift": {"fish": [{"id": "butterbelly", "weight": 0.78}]}}
		PetLooks.prize(model, fake, Vector3(0, -0.033, -0.223 * look.chord), 0.20, 4.0)
		_view(Vector3(0, 0.4, 0.33), Vector3(-2.25, 2.3, 8.1), 3.52)
	elif shot == "stingray":
		_view(Vector3(0.0, 0.13, 0.17), Vector3(1.05, 3.75, 6.15), 2.57)
	else:
		_view(Vector3(0, 0.35, 0.10), Vector3(-2.7, 2.9, 8.7), 4.76 if manta else 2.21)


func _bank() -> void:
	var k := MeshKit.new()
	var grass := Color("83a45d")
	k.box(Vector3(0, -0.55, 0), Vector3(40, 0.46, 40), grass.darkened(0.05))
	for i in 13:
		var a := i * TAU / 13.0
		k.blob(Vector3(cos(a) * 2.6, -0.30, sin(a) * 1.53), Vector3(2.6, 0.33, 2.14),
			grass.lightened(0.032 * (i % 4)), 6, 17)
	for i in 62:
		var a := i * 2.39996
		var r := 0.91 + (i % 17) * 0.22
		var at := Vector3(cos(a) * r, 0.02, sin(a) * r)
		if i % 4 == 0:
			Plants.flower(k, ["daisy", "lavender", "poppy"][i % 3], at, 0.45 + 0.04 * (i % 5), a)
		else:
			_leaf(k, at, 0.19 + 0.025 * (i % 6), i, false)
	for i in 12:
		var a := i * 2.4
		k.blob(Vector3(cos(a) * 1.65, -0.025, sin(a) * 1.55), Vector3(0.085, 0.046, 0.07), Color("d8c48d"), 4, 8)
	_mesh(k.commit())


func _land(shot: String) -> void:
	var otter := shot == "otter"
	var home := Base.Piece.new()
	home.kind = "otter_den" if otter else "duck_house"
	home.data = AnimalHome.fresh(home.kind)
	home.node = Node3D.new()
	set.add_child(home.node)
	var at := Vector3(-0.50, 0.0, -1.12) if not otter else Vector3(-0.06, 0.0, -0.30)
	var cabin := _mesh(Pieces.plain(home.kind), at)
	cabin.rotation.y = -0.20
	if otter:
		var pool := _mesh(AnimalModels.mesh("den_pool", AnimalModels.pool), at)
		pool.rotation.y = cabin.rotation.y
	else:
		_mesh(Homely.sample("frog_pond"), Vector3(1.42, 0.016, -0.58))
	var pet := AnimalHome.pet(-3.0, 49 if otter else 20)
	pet["hat"] = "pet_teapot" if otter else "pet_frog"
	var actor := AnimalView.actor(home, pet)
	set.add_child(actor)
	var facing := -0.69 if otter else 0.39
	var body_at := Vector3(0.27, 0.33, 0.58) if otter else Vector3(0.19, 0.03, 0.35)
	var angle := Basis(Vector3.UP, facing)
	var pose := AnimalMotion.Mode.PEBBLE if otter else AnimalMotion.Mode.WAIT
	var seen := Vector2(-100.0, 0)
	if shot == "petting":
		body_at = Vector3(0.06, 0.035, 0.57)
		seen = Vector2(Clock.now - 0.65, 0)
	actor.global_transform = Transform3D(angle.scaled(Vector3.ONE * float(actor.get_meta("scale"))), body_at)
	AnimalView.posture(actor, pet.seed, pose, seen.x, int(seen.y))
	PetLooks.land_dress(actor, home, pet)
	PetLooks.land_pose(actor, otter, pose, Clock.now, seen)
	if not otter and shot != "petting":
		for i in 2:
			var chick := AnimalHome.pet(AnimalHome.day() - 0.28, 2 + i)
			chick["hat"] = "pet_bow" if i == 0 else "pet_party"
			var little := AnimalView.actor(home, chick)
			set.add_child(little)
			var size_: float = little.get_meta("scale")
			little.global_transform = Transform3D(Basis(Vector3.UP, 0.42 - 0.93 * i).scaled(Vector3.ONE * size_),
				Vector3(0.86 - i * 1.22, 0.026, 0.43 + 0.42 * i))
			AnimalView.posture(little, chick.seed, AnimalMotion.Mode.WALK)
			PetLooks.land_dress(little, home, chick)
			PetLooks.land_pose(little, false, AnimalMotion.Mode.WALK, Clock.now, seen)
	if shot == "petting":
		camera.projection = Camera3D.PROJECTION_PERSPECTIVE
		camera.fov = 62.0
		camera.position = Vector3(0.13, 1.21, 1.49)
		camera.look_at(body_at + Vector3(0, 0.66, 0.03))
		var want: Array[Vector3] = [Paws.AWAY[0], Paws.AWAY[1]]
		var sure := [false, false]
		var point := actor.global_position + Vector3(-0.03, 0.66, 0.20)
		_paws._stroke_toward(want, sure, point, Clock.now - seen.x)
		_paws.show()
		for i in 15:
			_paws._place_arms(0.03, want, sure)
		_stage_hearts(actor.global_position + Vector3(0.25, 0.87, 0.01))
	else:
		_view(Vector3(0.13, 0.74 if otter else 0.72, 0.32), Vector3(1.75, 1.83, 6.5), 2.14 if otter else 2.69)


func _stage_hearts(at: Vector3) -> void:
	var k := MeshKit.new()
	var color := Color("faaba2")
	for i in 3:
		var s := 0.15 - i * 0.033
		var heart := at + Vector3(i * 0.11, i * 0.105, -i * 0.08)
		for side: float in [-1.0, 1.0]:
			k.blob(heart + Vector3(s * 0.22 * side, s * 0.1, 0.0), Vector3(0.35, 0.35, 0.09) * s, color, 5, 8)
		k.blob(heart + Vector3.DOWN * s * 0.14, Vector3(0.39, 0.34, 0.072) * s, color, 5, 8)
		k.blob(heart + Vector3.DOWN * s * 0.35, Vector3(0.17, 0.27, 0.059) * s, color, 5, 8)
	_mesh(k.commit())


func _room() -> void:
	var k := MeshKit.new()
	for i in 16:
		var tint := Color("ab7654").lightened(0.055 * (i % 3))
		var z := (i - 8.0) * 0.44
		k.box(Vector3(0, -0.13, z), Vector3(9.6, 0.20, 0.429), tint)
	for i in 10:
		var y := (i + 0.5) * 0.29
		k.box(Vector3(0, y, -2.8), Vector3(9.6, 0.279, 0.18), Color("a97857").lightened(0.045 * (i % 3)))
	_mesh(k.commit())
	var p := _mesh(Pieces.plain("pot"), Vector3(-1.59, 0.05, -0.42))
	p.rotation.y = 0.23
	var greens := MeshKit.new()
	for i in 8:
		var a := i * 2.4
		var at := Vector3(-1.59 + cos(a) * 0.15, 0.3, -0.42 + sin(a) * 0.18)
		Plants.flower(greens, "bluebell" if i % 3 else "daisy", at, 0.81 - 0.04 * (i % 5), a)
	_mesh(greens.commit())
	var lamp := _mesh(AnimalModels.mesh("wax_lantern", AnimalModels.lantern_glass), Vector3(1.47, 0.08, -0.47))
	lamp.scale = Vector3.ONE * 0.83


func _display(small: bool) -> void:
	var d := Cute.fresh_tank()
	d.w = 1.55 if small else 2.34
	d.d = 0.75 if small else 1.04
	d.h = 0.75 if small else 1.27
	d.shape = 0 if small else 2
	d.plants = [0, 2, 1, 3, 4, 1]
	d.decor = [0, 1, 3]
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.66, 0.92, 0.96, 0.16)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.metallic = 0.13
	glass.roughness = 0.27
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var frame := Pieces.plain("tank") if small else Cute.tank_solid(d)
	var panes := Pieces.plain("tank_water") if small else Cute.tank_glass(d)
	_mesh(frame)
	var pane := _mesh(panes, Vector3.ZERO, glass)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var swimmers := [[0, "pet_sleep", Vector3(0.03, 0.88, 0.15), 0.67]] if small else [
		[1, "pet_crown", Vector3(0.13, 1.16, 0.21), 0.69],
		[7, "pet_chef", Vector3(-0.51, 0.91, 0.17), 0.52],
		[11, "pet_snorkel", Vector3(0.65, 0.86, 0.19), 0.49],
		[8, "pet_flowers", Vector3(-0.52, 1.43, 0.12), 0.46],
	]
	for i in swimmers.size():
		var row: Array = swimmers[i]
		var species: int = row[0]
		var fish := _mesh(FishMesh.get_mesh(species), row[2], Sealife.skin())
		fish.scale = Vector3.ONE * row[3]
		fish.rotate_y(2.4 - 1.12 * (i % 3))
		FishMesh.animate(fish, species)
		fish.set_instance_shader_parameter("swim_phase", Clock.now * 6.0 + i)
		var fit := PetLooks.fish_hat(species)
		PetHats.put(fish, row[1], fit.origin, fit.basis.x.length())
	_view(Vector3(-0.02, 0.75 if small else 1.04, 0.03), Vector3(1.09, 1.26, 7.5), 1.69 if small else 2.21)
