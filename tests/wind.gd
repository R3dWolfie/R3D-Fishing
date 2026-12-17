extends Bot
## tools/test.sh wind

func _ready() -> void:
	_weather()
	_springs()
	_hand_motion()
	await start()
	Net.play_solo()
	await wait(0.25)
	await _rooms()
	await _trunks()
	await _footprints()
	await _held()
	_sound()
	Net.leave()
	await wait(0.2)
	finish()


func _weather() -> void:
	var at := Vector3(14.27, 2.1, -17.66)
	var field := Wind.weather(168.0, 840.0)
	check(field == Wind.weather(168.0, 840.0) and Wind.sample(at, field) == Wind.sample(at, Wind.weather(168.0, 840.0)),
		"the same position and world time give the same wind")
	var origin := Vector2(at.x, at.z)
	var step := 27.0
	var first := Wind.FRONT.dot(origin) / Wind.FRONT_SPEED + 1.5
	var crest := Wind.gust(origin, first)
	var ahead := origin + Wind.FRONT * step
	check(crest > 0.4 and Wind.gust(ahead, first) < crest * 0.5
		and absf(Wind.gust(ahead, first + step / Wind.FRONT_SPEED) - crest) < 0.0001,
		"the gust reaches the next patch %.2f seconds later" % (step / Wind.FRONT_SPEED))
	var calm := Wind.weather(840.0 * 0.87, 840.0).z
	var breezy := Wind.weather(840.0 * 0.48, 840.0).z
	check(calm < field.z and field.z < breezy and Wind.exposure(1.0) > Wind.exposure(8.0)
		and Wind.exposure(25.0) > Wind.exposure(8.0), "night calms down, afternoon picks up, shore and hill are exposed")


func _springs() -> void:
	var points := PackedVector3Array()
	for fps in [20, 60, 240]:
		var spring := HandSway.Spring.new()
		spring.speed = Vector3(1.5, -2.2, 3.0)
		var step := 1.0 / float(fps)
		var rest := Vector3.ZERO
		for i in (fps / 4):
			spring.step(Vector3(0.07, -0.08, 0.06), step, 22.0, 0.69)
		points.append(spring.value)
		for i in fps:
			rest = spring.step(Vector3.ZERO, step, 22.0, 0.69)
		check(rest.length() < 0.0001 and spring.speed.length() < 0.0001,
			"hand spring settles within a second at %d fps (%.8f m)" % [fps, rest.length()])
	check(points[0].distance_to(points[1]) < 0.000001 and points[1].distance_to(points[2]) < 0.000001,
		"hand spring reaches the same position at 20, 60 and 240 fps")


func _hand_motion() -> void:
	var paths: Array[PackedVector3Array] = []
	for fps in [20, 60, 240]:
		var hand := HandSway.new()
		var motion := PackedVector3Array()
		var step := 1.0 / float(fps)
		hand.step(step, Vector2.ZERO, Vector3.ZERO, true, false)
		for i in range(1, fps * 2 + 1):
			var t := i * step
			var look := Vector2(0.48 * sin(t * 4.5), 0.16 * sin(t * 3.0))
			# Put the same quick flick in one frame at each rate.
			if t >= 0.5:
				look.x += 0.46
			hand.step(step, look, Vector3.RIGHT * 0.6 + Vector3.FORWARD * 5.0, true, false)
			if i % (fps / 10) == 0:
				motion.append(hand.offset.value)
		paths.append(motion)
	var most := 0.0
	for i in paths[2].size():
		most = maxf(most, maxf(paths[0][i].distance_to(paths[2][i]), paths[1][i].distance_to(paths[2][i])))
	check(most < 0.027, "walking and a quick turn stay within %.3f m across frame rates" % most)


func _rooms() -> void:
	var b := world.base
	var cave := Vector3.ZERO
	for hall: Dictionary in world.caves.halls:
		if hall.land and world.caves.is_inside(hall.at):
			cave = hall.at
			break
	check(cave != Vector3.ZERO and world.wind_sheltered(cave) and world.wind_at(cave) == Vector2.ZERO, "air in a cave is still")
	check(world.wind_at(Vector3(0, -3, -50)) == Vector2.ZERO, "air wind vanishes under water")
	var cell := Vector3i(3, 0, -17)
	var inside := Pieces.center(cell) + Vector3.UP
	var pod := cell + Vector3i(2, -2, 0)
	var foliage := inside - Vector3.UP
	var rooms: Array = [
		[1, "floor", cell, 0, Vector3.ZERO, 0.0, {}],
		[2, "roof", cell + Vector3i.UP, 0, Vector3.ZERO, 0.0, {}],
		[3, "wall", cell, 0, Vector3.ZERO, 0.0, {}],
		[4, "window", cell, 1, Vector3.ZERO, 0.0, {}],
		[5, "door", cell, 2, Vector3.ZERO, 0.0, {}],
		[6, "wall", cell, 3, Vector3.ZERO, 0.0, {}],
		[7, "pod", pod, 0, Vector3.ZERO, 0.0, {}],
		[8, "bunting", cell, 0, foliage, 0.0, {}],
		[9, "sign", cell, 0, foliage + Vector3.RIGHT * 0.6, 0.0, {"text": "Walk to the beach"}],
		[10, "campfire", cell, 0, foliage, 0.0, {}],
		[11, "campfire", cell, 0, foliage + Vector3.RIGHT * 2.0, 0.0, {}]
	]
	b.load_state(rooms)
	var bunting: MeshInstance3D
	for child: Node in b.pieces[8].node.get_children():
		if child is MeshInstance3D and child.has_meta("wind"):
			bunting = child
	var sign_piece: Base.Piece = b.pieces[9]
	check(sign_piece.parts.words.text == "Walk to the beach" and sign_piece.parts.letters.mesh != null, "saved sign lettering is rendered with the hanging board")
	check(world.wind_sheltered(inside) and world.wind_at(inside) == Vector2.ZERO and bunting != null
		and bool(bunting.get_instance_shader_parameter("wind_shelter")), "a roof and four walls shelter furnishings")
	var pod_air := Pieces.center(pod) + Vector3.UP
	check(world.wind_sheltered(pod_air) and world.wind_at(pod_air) == Vector2.ZERO, "air in a pod is still")
	await get_tree().process_frame
	await get_tree().process_frame
	var smoke: MultiMesh = b._smoke_tiles.values()[0].multimesh
	var sources: Dictionary = b._smoke_sources.values()[0]
	check(b._smoke_tiles.size() == 1 and smoke.instance_count == 2 and sources[10].w == 1.0 and sources[11].w == 0.0,
		"two fires share a smoke batch while the indoor plume rises straight up")
	b._remove(6)
	check(not world.wind_sheltered(inside) and world.wind_at(inside).length() > 0.0
		and not bool(bunting.get_instance_shader_parameter("wind_shelter")), "taking down a wall lets the wind back in")


func _trunks() -> void:
	var harvest := world.harvest
	var palm := harvest.kinds.find("palm")
	var node: Node3D = harvest._nodes[palm]
	var wild: StaticBody3D = node.get_child(1)
	var wild_shape: CollisionShape3D = wild.get_child(0)
	var wild_at := wild_shape.global_transform
	var draw: MeshInstance3D = node.get_child(0)
	var b := world.base
	b.load_state([[1, "tree_pine", Vector3i.ZERO, 0, Vector3(20, 1.8, -22), 0.0, {"grown": 1.0}]])
	var tree: Base.Piece = b.pieces[1]
	var planted: CollisionShape3D = tree.parts.body.get_child(0)
	var planted_at := planted.global_transform
	harvest._struck(palm)
	harvest.strike(tree.parts.tree, tree.pos + Vector3.UP, true)
	await wait(0.075)
	var cylinder := wild_shape.shape as CylinderShape3D
	check(draw.rotation.length() > 0.01 and tree.parts.tree.rotation.length() > 0.01, "wild and planted trees still wobble when chopped")
	check(wild_at == wild_shape.global_transform and planted_at == planted.global_transform
		and is_equal_approx(cylinder.radius, 0.3) and is_equal_approx(cylinder.height, 4.0),
		"wind and axe hits leave both trunk colliders fixed at the original size")
	await wait(0.24)
	check(draw.rotation.is_zero_approx() and tree.parts.tree.rotation.is_zero_approx(), "chop wobble returns both trees to their rest angle")


func _footprints() -> void:
	var player := me()
	player.set_physics_process(false)
	player.swimming = false
	var foot := Vector3(15, world.terrain.height(15, -16), -16)
	player.teleport(foot)
	var field := world.wind
	field._steps_left = 0.0
	field.advance(0.05, foot, world.players)
	player.global_position += Vector3.RIGHT * 0.36
	field.advance(0.06, foot, world.players)
	var at := player.global_position
	var tile := Vector2i((Vector2(at.x, at.z) / Wind.STEP_CELL).floor())
	var cell := Vector2i(posmod(tile.x, Wind.STEPS_SIDE), posmod(tile.y, Wind.STEPS_SIDE))
	var touch := field._steps.get_pixelv(cell)
	check(is_equal_approx(touch.r, at.x) and is_equal_approx(touch.g, at.y) and is_equal_approx(touch.b, at.z),
		"walking leaves a local grass bend at foot height")
	field.advance(0.82, foot, world.players)
	check(field._steps_time - field._steps.get_pixelv(cell).a > 0.8, "standing still lets the grass recover")
	Settings.put("plants", 0.3)
	await get_tree().process_frame
	await get_tree().process_frame
	var palm_index := world.harvest.kinds.find("palm")
	var palm: MeshInstance3D = world.harvest._nodes[palm_index].get_child(0)
	var material: ShaderMaterial = palm.material_override
	check(not world.scenery._drift.visible and material.get_shader_parameter("deform") == Scenery.Motion.PALM,
		"Light drops drifting leaves and sand while palms keep moving")
	Settings.put("plants", 1.0)


func _held() -> void:
	var player := me()
	player.set_physics_process(false)
	player.teleport(Vector3(0, Scenery.DECK, -41))
	player.swimming = false
	check(Settings.row("sway").base == 1.0, "Sway defaults to 100%")
	Settings.put("sway", 0.0)
	player.yaw = 0.9
	await get_tree().process_frame
	await get_tree().process_frame
	check(player._grip.transform.is_equal_approx(Transform3D.IDENTITY)
		and player.camera.global_basis.is_equal_approx(player.look_basis()), "Sway at 0% disables held motion and camera lean")
	Settings.put("sway", 0.5)
	player.yaw += 0.8
	await get_tree().process_frame
	await get_tree().process_frame
	check(Settings.now.sway == 0.5 and player._grip.rotation.length() > 0.0001
		and not player.camera.global_basis.is_equal_approx(player.look_basis()), "Sway at 50% moves both grip and camera")
	player.hook = Vector3(1.7, -1.7, -44)
	player.bobber = Vector3(1.7, 0.0, -44)
	player.line = Player.Line.OUT
	await get_tree().process_frame
	await get_tree().process_frame
	var vertices: PackedVector3Array = player._line_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(vertices[0].is_equal_approx(player.rod_tip()) and vertices[12].is_equal_approx(player._float.global_position),
		"the drawn line starts at the moving rod tip and reaches the float")
	player.angler._charge(0.016)
	check(player.bobber.is_equal_approx(player.rod_tip()), "the cast starts the float at the flexed tip")
	Settings.put("sway", 1.0)


func _sound() -> void:
	Sfx.wind_ambience(1.2, false, false, 2.0)
	var outside: float = Sfx._wind.volume_db
	var leaves: float = Sfx._leaves.volume_db
	Sfx.wind_ambience(1.2, true, false, 2.0)
	check(Sfx._wind.bus == "Nature" and Sfx._leaves.bus == "Nature"
		and Sfx._wind.volume_db < outside - 15.0 and Sfx._leaves.volume_db < leaves - 25.0,
		"wind and leaves use Nature and lose their high rustle indoors")
	Sfx.wind_ambience(1.2, false, true, 2.0)
	check(Sfx._wind.stream_paused and Sfx._leaves.stream_paused, "submerging silences both wind loops")
