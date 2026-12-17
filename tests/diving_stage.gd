extends Bot
## The diving kit in its own water and on different animals.

const VIEWS := ["goggles", "deep", "lights", "scooter", "bell", "ring", "watch", "stand"]
var out := ""
var only := ""
var shot := Camera3D.new()
var stage: Node3D
var warm := Color("ffcb95")


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if out.is_empty():
		get_tree().quit(1)
		return
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.pixels = 0
	main._fit_pixels()
	get_viewport().msaa_3d = Viewport.MSAA_2X
	Settings.now.shake = 0.0
	Settings.now.shadows = 1
	Settings.now.bubbles = true
	Settings.now.wildlife = false
	Net.play_solo()
	world.clock.set_process(false)
	world.lurker.set_physics_process(false)
	world.shoal.set_physics_process(false)
	world.finds.set_physics_process(false)
	world.diving.set_physics_process(false)
	me().set_physics_process(false)
	me().hands.set_physics_process(false)
	me().angler.set_physics_process(false)
	main.hud.set_process(false)
	main.hud._root.hide()
	world.reef.hide()
	world.diving.hide()
	world.add_child(shot)
	shot.far = 900.0
	for view: String in VIEWS:
		if only and view not in only.split(","):
			continue
		me().hide()
		Controls.clean = true
		shot.make_current()
		stage = Node3D.new()
		world.add_child(stage)
		match view:
			"goggles": _goggles()
			"deep": _deep()
			"lights": _lights()
			"scooter": _scooter()
			"bell": _bell()
			"ring": _ring()
			"watch": _watch()
			"stand": _stand()
		for f in 4:
			await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var path := out.path_join(view + ".webp")
		var err := picture.save_webp(path, true, 0.94)
		print("PICTURE  %s (%s)" % [path, error_string(err)])
		if err != OK:
			get_tree().quit(1)
			return
		me().dive.line.clear()
		stage.queue_free()
		await get_tree().process_frame
	Net.leave()
	finish()


func _look(at: Vector3, toward: Vector3, fov: float) -> void:
	shot.position = at
	shot.look_at(toward)
	shot.fov = fov


func _animal(species: String, at: Vector3, turn: float, kit: int, color: int) -> Critter:
	var c := Critter.new()
	c.look = Wardrobe.of_animal(species)
	c.look.body = "rounder"
	c.look.mark = color
	c.world_animation = true
	c.animation_offset = float(color) * 0.29
	c.position = at
	c.rotation.y = turn
	c.dive_bits = kit
	stage.add_child(c)
	return c


func _pearl_light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var key := OmniLight3D.new()
	key.light_color = color
	key.light_energy = energy
	key.omni_range = reach
	key.position = at
	stage.add_child(key)


func _ground(x: float, z: float) -> Vector3:
	return Vector3(x, world.terrain.height(x, z), z)


func _goggles() -> void:
	Clock.now = Clock.DAY * 0.35
	var at := _ground(42.3, 45.8) + Vector3.UP * 0.12
	var a := _animal("otter", at + Vector3(-0.64, 0.08, 0.09), 0.17, DiveGear.MASK, 9)
	var b := _animal("rabbit", at + Vector3(0.64, 0.04, -0.07), -0.24, DiveGear.SNORKEL, 2)
	a.head.rotation.y = 0.11
	b.head.rotation.y = -0.09
	_garden(at, 2.2, 28)
	_coral(at + Vector3(1.65, 0.0, 1.7), 0.60)
	_pearl_light(at + Vector3(-1.1, 2.2, -2.5), warm, 2.4, 7.0)
	_look(at + Vector3(0.0, 1.53, -4.0), at + Vector3.UP * 1.03, 35.0)


func _deep() -> void:
	Clock.now = Clock.DAY * 0.31
	var at := _ground(86.3, 51.0) + Vector3.UP * 0.10
	var fox := _animal("fox", at + Vector3(-1.22, 0.03, 0.12), 0.25, DiveGear.BELT | DiveGear.FILLED, 3)
	var rhino := _animal("rhino", at + Vector3(0.03, -0.03, 0.05), -0.88, DiveGear.LINE, 2)
	var dog := _animal("dog", at + Vector3(1.21, 0.14, -0.04), -0.21, DiveGear.WATCH, 12)
	_garden(at, 2.8, 43)
	fox.pace = 0.85
	rhino.wave.x = 0.27
	dog.wave.x = 0.82
	dog.head.rotation.x = 0.13
	_pearl_light(at + Vector3(0.0, 2.0, -2.1), warm, 2.1, 7.5)
	_look(at + Vector3(0.12, 1.65, -5.3), at + Vector3.UP * 0.95, 36.0)


func _lights() -> void:
	Clock.now = Clock.DAY * 0.75
	var at := _ground(146.0, -12.9) + Vector3.UP * 0.08
	var cat := _animal("cat", at + Vector3(-0.77, 0.0, 0.08), 0.19, DiveGear.HEAD_LAMP | DiveGear.LIT, 13)
	var dragon := _animal("dragon", at + Vector3(0.51, 0.0, -0.28), -0.12, DiveGear.SUIT, 26)
	var sheep := _animal("sheep", at + Vector3(1.68, 0.05, 0.10), -0.21, 0, 4)
	_prop(sheep.hand, Items.mesh_of("air_bottle"), Vector3(0, 0.10, -0.16), 0.72)
	_garden(at, 2.9, 52)
	_coral(at + Vector3(-1.8, 0.0, 0.70), 0.72)
	cat.head.rotation.x = -0.09
	dragon.head.rotation.y = 0.15
	_pearl_light(at + Vector3(-0.7, 2.0, -1.95), Color("ffc890"), 2.1, 6.0)
	_pearl_light(at + Vector3(1.3, 0.85, 1.7), Color("80bacd"), 2.35, 5.0)
	_look(at + Vector3(0.31, 1.50, -5.27), at + Vector3(0.35, 0.96, 0), 37.0)


func _scooter() -> void:
	Clock.now = Clock.DAY * 0.55
	var at := _ground(85.7, 47.0)
	_garden(at + Vector3(5.3, 0, 1.8), 2.8, 214)
	at.y += 1.42
	me().teleport(at)
	me().yaw = -1.93
	me().pitch = -0.04
	me().swimming = true
	me().under = true
	me().dive.worn = DiveGear.MASK
	Save.give({"sea_scooter": 1})
	me().hold("sea_scooter")
	me().dive.motor = true
	me().lamp = true
	me().show()
	Controls.clean = false
	me().camera.make_current()
	var friend := _animal("cheetah", at + Vector3(4.7, 1.12, 0.52), 1.29, 0, 8)
	friend.swimming = true
	var steed := _prop(friend.hand, Items.mesh_of("sea_scooter"), Vector3(-0.24, 0.10, -0.12), 0.79)
	steed.rotation.y = -0.2
	_pearl_light(at + Vector3(1.3, 2.1, -0.62), Color("a9cce2"), 0.75, 6.0)


func _bell() -> void:
	Clock.now = Clock.DAY * 0.39
	var at := _ground(156.3, -16.8) + Vector3.UP * 0.1
	var piece := Base.Piece.new()
	piece.kind = "air_bell"
	piece.pos = at
	piece.node = Node3D.new()
	piece.node.position = at
	stage.add_child(piece.node)
	var body := StaticBody3D.new()
	piece.node.add_child(body)
	DiveLooks.furnish(world.base, piece, piece.node, body)
	var a := _animal("otter", at + Vector3(-0.43, 0.69, 0.28), 0.0, DiveGear.MASK, 8)
	var b := _animal("wolf", at + Vector3(0.42, 0.69, 0.28), -0.09, DiveGear.SUIT, 12)
	a.sitting = true
	b.sitting = true
	a.head.rotation.y = -0.14
	b.head.rotation.y = 0.19
	_pearl_light(at + Vector3(0.2, 2.2, -2.2), warm, 1.65, 6.0)
	_garden(at, 2.5, 157)
	_coral(at + Vector3(1.9, 0.0, 1.40), 0.74)
	_pearl_light(at + Vector3(0.8, 1.5, 1.8), Color("90cdd4"), 1.2, 5.0)
	_look(at + Vector3(1.72, 1.72, -6.4), at + Vector3.UP * 1.19, 37.0)


func _ring() -> void:
	Clock.now = Clock.DAY * 0.654
	var at := Vector3(7.7, 0.0, -60.6)
	at.y = Ocean.height(at.x, at.z) + 0.065
	var otter := _animal("lion", at + Vector3(0.0, -0.50, 0.11), -0.33, 0, 8)
	otter.floating = true
	otter.sitting = true
	otter.head.rotation.x = -0.32
	var tyre := _prop(stage, DiveLooks.ring(1), at, 1.0)
	tyre.rotation = Vector3(0.035, -0.33, 0.02)
	var rod := RodModel.new()
	otter.hand.add_child(rod)
	rod.rotation.x = 0.60
	rod.rotation.z = -0.47
	var friend := _animal("cat", at + Vector3(1.43, -0.78, -0.27), 1.09, DiveGear.MASK, 2)
	friend.swimming = true
	friend.head.rotation.x = 0.94
	_pearl_light(at + Vector3(-0.8, 2.0, -2.1), warm, 2.1, 6.0)
	_look(at + Vector3(-1.75, 1.56, -5.05), at + Vector3(0.43, 0.39, 0), 39.0)


func _prop(root: Node3D, mesh: Mesh, at: Vector3, size: float) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = Scenery.material()
	m.position = at
	m.scale = Vector3.ONE * size
	root.add_child(m)
	return m


func _garden(at: Vector3, wide: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var kinds: Array[ReefModels.Kind] = [ReefModels.Kind.BRAIN, ReefModels.Kind.TABLE,
		ReefModels.Kind.FAN, ReefModels.Kind.SPONGE, ReefModels.Kind.STALKS, ReefModels.Kind.ANEMONE]
	var tones := [Color("ce8799"), Color("e8b777"), Color("a4b3ae"), Color("c790b5"), Color("9ab1d6"), Color("d9a680")]
	for i in 16:
		var x := (-1.0 if i % 2 == 0 else 1.0) * rng.randf_range(wide, wide + 3.5)
		var z := rng.randf_range(-1.6, 4.9)
		var site := _ground(at.x + x, at.z + z)
		if absf(site.y - at.y) > 1.5:
			site.y = at.y - 0.26
		var m := _prop(stage, ReefModels.make(kinds[i % kinds.size()], rng), site, rng.randf_range(0.49, 0.94))
		m.rotation.y = rng.randf_range(-PI, PI)
		m.set_instance_shader_parameter("paint", tones[i % tones.size()])


func _watch() -> void:
	Clock.now = Clock.DAY * 0.43
	var at := _ground(43.5, 45.9) + Vector3.UP * 0.55
	me().teleport(at)
	me().yaw = 0.85
	me().pitch = -0.88
	me().under = true
	me().swimming = true
	me().depth = Ocean.height(at.x, at.z) - me().eye().y
	me().oxygen = 19.0
	me().dive.motor = false
	me().lamp = false
	me().dive.worn = DiveGear.WATCH | DiveGear.LINE | DiveGear.MASK
	me().dive.line.end = me().eye() + Vector3(-5.9, 0.9, -3.5)
	me().dive.line.route = PackedVector3Array([me().eye() + Vector3(-3.0, 0.05, -2.15)])
	me().hold("rod")
	me().held = "hand"
	me().show()
	Controls.clean = false
	me().camera.make_current()
	_garden(at, 1.7, 155)
	_coral(at + Vector3(-1.63, -0.18, -1.42), 0.59)


func _stand() -> void:
	Clock.now = Clock.DAY * 0.29
	var at := Vector3(0.11, Scenery.DECK, -49.2)
	var stand := _prop(stage, Pieces.plain("scooter_stand"), at, 1.0)
	stand.rotation.y = -0.27
	var dial := _prop(stand, DiveLooks.stand_dial(), Vector3(0, 0.40, -0.269), 1.0)
	dial.material_override = DiveLooks._dial_material
	var horse := _prop(stand, Items.mesh_of("sea_scooter"), Vector3(0, 0.82, 0.08), 0.81)
	horse.rotation.y = 0.5
	var prop := _prop(horse, DiveLooks.propeller(), Vector3(0, 0, 0.52), 1.0)
	prop.rotation.z = 0.42
	var animal := _animal("coyote", at + Vector3(0.76, 0, 0.18), -0.50, 0, 11)
	animal.wave.x = 0.59
	_look(at + Vector3(-1.9, 1.77, -3.38), at + Vector3(0.25, 0.87, 0.0), 34.0)


func _coral(at: Vector3, size: float) -> void:
	var coral := world.diving._coral_picture(at, 0)
	coral.reparent(stage)
	coral.scale = Vector3.ONE * size
