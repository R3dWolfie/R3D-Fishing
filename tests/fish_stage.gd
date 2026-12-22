extends Node3D
## Island fish up close on a plain background: tools/shots.sh /folder fish[:name,name]
## One picture per fish (side, above, three quarters, and its act), a lineup with
## silhouettes, every act half and fully open, tamed ones wearing hats, and their pictures
## in the fish log.

const SHOTS := ["seam_fin", "brickback", "wickflash", "velvet_dace", "acorn_skate", "lineup", "acts", "pets", "log"]
const HATS := ["pet_flowers", "pet_chef", "pet_wizard", "pet_bow", "pet_party"]

var scene: Node3D
var camera := Camera3D.new()
var sky := Environment.new()
var material := ShaderMaterial.new()
var shadow := StandardMaterial3D.new()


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
	# The same material a swimming fish gets.
	material.shader = preload("res://shaders/fish.gdshader")
	shadow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.albedo_color = Color("2d2a3a")
	var light := WorldEnvironment.new()
	light.environment = sky
	add_child(light)
	sky.background_mode = Environment.BG_COLOR
	sky.background_color = Color("e9e4d6")
	sky.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	sky.ambient_light_color = Color("e7e8d8")
	sky.ambient_light_energy = 0.5
	sky.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	sky.glow_enabled = true
	sky.glow_intensity = 0.25
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-50, -35, 0)
	sun.light_color = Color("fff0d8")
	sun.light_energy = 1.0
	add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, 140, 0)
	fill.light_color = Color("b8d6e0")
	fill.light_energy = 0.35
	add_child(fill)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 2.6
	camera.position = Vector3(0, 0, 10)
	camera.far = 30.0
	add_child(camera)
	camera.make_current()
	RenderingServer.global_shader_parameter_set("wave_time", 0.0)
	RenderingServer.global_shader_parameter_set("lamp_call", Vector4(0, -999, 0, -999))
	for key: String in SHOTS:
		if not only.is_empty() and not key in only.split(","):
			continue
		scene = Node3D.new()
		add_child(scene)
		camera.size = 2.6
		match key:
			"lineup": _lineup()
			"acts": _acts()
			"log": _log()
			"pets": _pets()
			_:
				var species := FishDB.ids().find(key)
				print("NOTE  %s has %d triangles" % [key, FishMesh.get_mesh(species).get_faces().size() / 3])
				_fish(species)
		for i in 6:
			await RenderingServer.frame_post_draw
		var path := "%s/fish-%s.png" % [out, key]
		var error := get_viewport().get_texture().get_image().save_png(path)
		print("PICTURE  %s (%s)" % [path, error_string(error)])
		if error != OK:
			get_tree().quit(1)
			return
		scene.queue_free()
		await get_tree().process_frame
	get_tree().quit()


## Nose to the left in every view.
func _turn(view: String) -> Basis:
	match view:
		"side": return Basis(Vector3.UP, PI / 2)
		"above": return Basis(Vector3.BACK, PI / 2) * Basis(Vector3.RIGHT, PI / 2)
	return Basis(Vector3.RIGHT, 0.5) * Basis(Vector3.UP, PI / 2 + 0.62)


func _place(species: int, at: Vector3, view: String, size: float, act := 0.0, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = FishMesh.get_mesh(species)
	mi.material_override = material if mat == null else mat
	mi.transform = Transform3D(_turn(view).scaled(Vector3.ONE * size), at)
	scene.add_child(mi)
	FishMesh.animate(mi, species)
	mi.set_instance_shader_parameter("swim_phase", 1.1)
	mi.set_instance_shader_parameter("split", act)
	return mi


## A soft card behind a view, darker for things that light up at night.
func _card(at: Vector3, size: Vector2, tone: Color) -> void:
	var card := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = size
	card.mesh = quad
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.albedo_color = tone
	card.material_override = paint
	card.position = at + Vector3(0, 0, -3)
	scene.add_child(card)


func _fish(species: int) -> void:
	var s := FishDB.get_species(species)
	var night: bool = s.get("act", "") == "night"
	var views := [["side", Vector3(-0.98, 0.65, 0), 0.0], ["above", Vector3(0.98, 0.65, 0), 0.0],
		["three", Vector3(-0.98, -0.65, 0), 0.0], ["three", Vector3(0.98, -0.65, 0), 1.0]]
	for v: Array in views:
		var tone := Color("f3efe4") if v[2] < 0.5 else (Color("27344f") if night else Color("dfe9ea"))
		_card(v[1], Vector2(1.92, 1.26), tone)
		_place(species, v[1], v[0], 1.15, v[2])


## All five next to each other: in colour, then as shadows from the side and from above.
func _lineup() -> void:
	camera.size = 3.0
	for n in 5:
		var species := FishDB.ids().find(IsleCraft.FISH[n][0])
		var x := -1.84 + n * 0.92
		_place(species, Vector3(x, 1.05, 0), "three", 0.78)
		_place(species, Vector3(x, 0.32, 0), "side", 0.78, 0.0, shadow)
		_place(species, Vector3(x, -0.42, 0), "above", 0.78, 0.0, shadow)
		_place(species, Vector3(x, -1.1, 0), "three", 0.78, 1.0)


## Each one coming apart: half way and all the way, at a few points in its swim.
func _acts() -> void:
	camera.size = 3.0
	for n in 5:
		var species := FishDB.ids().find(IsleCraft.FISH[n][0])
		var x := -1.84 + n * 0.92
		for row in 3:
			var fish := _place(species, Vector3(x, 0.95 - row * 0.95, 0), "three", 0.8, [0.0, 0.5, 1.0][row])
			fish.set_instance_shader_parameter("swim_phase", 2.0 + row * 2.3)


## Tamed, each with a hat where a pet's goes.
func _pets() -> void:
	var pet_skin := Sealife.skin()
	for n in 5:
		var species := FishDB.ids().find(IsleCraft.FISH[n][0])
		var at := Vector3(-1.25 + (n % 3) * 1.25, 0.6, 0) if n < 3 else Vector3(-0.62 + (n - 3) * 1.25, -0.62, 0)
		var fish := _place(species, at, "three", 1.0, 0.0, pet_skin)
		var fit := PetLooks.fish_hat(species)
		PetHats.put(fish, HATS[n], fit.origin, fit.basis.x.length())


## The little pictures in the fish log, at twice their size.
func _log() -> void:
	var layer := CanvasLayer.new()
	scene.add_child(layer)
	var row := HBoxContainer.new()
	row.position = Vector2(20, 240)
	row.add_theme_constant_override("separation", 10)
	layer.add_child(row)
	for n in 5:
		row.add_child(Hud.portrait(FishDB.ids().find(IsleCraft.FISH[n][0]), Vector2(160, 112)))
	var flat := []
	var sizes := []
	for i in FishDB.LIST.size():
		var box := FishMesh.get_mesh(i).get_aabb()
		if box.size.x > box.size.y * 2.5:
			flat.append(FishDB.get_species(i).name)
		sizes.append("%s %d" % [FishDB.get_species(i).id, FishMesh.get_mesh(i).get_faces().size() / 3])
	print("NOTE  leaning in the log: %s" % [flat])
	print("NOTE  triangles: %s" % ", ".join(sizes))
