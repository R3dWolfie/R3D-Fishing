extends Bot

var _folder := ""
var _group := ""
var _cam := Camera3D.new()


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			_group = arg.trim_prefix("--only=")
	if _folder.is_empty():
		get_tree().quit(1)
		return
	seed(89)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Settings.now.wildlife = true
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	await wait(0.1)
	world.lurker.set_physics_process(false)
	world.racing.set_physics_process(false)
	Net.set_rule("rain", 0)
	world.add_child(_cam)
	_cam.far = 950.0
	_cam.make_current()
	me().set_physics_process(false)
	me().hands.set_physics_process(false)
	Controls.clean = true
	if _group.is_empty() or _group == "notice":
		await _notice()
	if _group.is_empty() or _group == "course":
		await _course()
	if _group.is_empty() or _group == "shelf":
		await _shelf()
	if _group.is_empty() or _group == "arches":
		await _arches()
	Net.leave()
	await get_tree().process_frame
	finish()


func _notice() -> void:
	Clock.now = Clock.DAY * (Clock.NIGHT_AT + 0.002)
	await wait(0.15)
	var notice := world.contest
	var card := FishingContest.event_for(1)
	card.top = [
		{"name": "Wicket", "score": 0.46, "weight": 0.46},
		{"name": "Ana", "score": 0.43, "weight": 0.43},
		{"name": "Marm", "score": 0.41, "weight": 0.41},
	]
	notice._board(FishingContest.event_for(1).merged({"top": []}), card, 4.2)
	var at := notice.board.global_position
	_pose(at + Vector3(3.55, 1.82, -0.56), at + Vector3(0.0, 1.46, 0.03), 47)
	await _snap("notice")


func _course() -> void:
	Clock.now = Clock.DAY * 0.595
	var course: Dictionary = world.racing.courses[RaceCourses.HOME]
	var bell: Node3D = world.racing._ready_art[RaceCourses.HOME].get_parent()
	var model := Node3D.new()
	var at := bell.position
	world.add_child(model)
	model.position = at + Vector3(3.9, 0.05, -2.0)
	model.rotation.y = -0.7
	AcornModel.dress(model)
	var floaty := Node3D.new()
	world.add_child(floaty)
	floaty.position = at + Vector3(1.9, 0.0, -1.0)
	RaceLooks.write_number(RaceLooks.buoy(floaty, false), "1")
	world.racing.preview(RaceCourses.HOME)
	_pose(at + Vector3(-5.9, 2.76, -3.48), at + Vector3(1.69, 0.81, -0.36), 53)
	await _snap("course")


func _shelf() -> void:
	Clock.now = Clock.DAY * 0.37
	var at := Vector3(-1.03, Scenery.DECK, -39.0)
	var stand := Node3D.new()
	world.add_child(stand)
	stand.position = at
	stand.rotation.y = PI * 0.5
	RaceLooks.mesh(stand, Pieces.plain("trophy_shelf"))
	for i in 3:
		var ribbon := Node3D.new()
		stand.add_child(ribbon)
		ribbon.position = Vector3((i - 1) * 0.45, 1.23, 0)
		RaceLooks.mesh(ribbon, Pieces.plain(RacePieces.RIBBONS[i]))
		var day := 1 + i * 7
		RacePieces.ribbon_label(ribbon, "Day %d\n%s" % [day, FishingContest.title(FishingContest.event_for(day))])
	for side: float in [-0.40, 0.20]:
		var cup := RaceLooks.mesh(stand, Pieces.plain("race_cup"))
		cup.position = Vector3(side, 0.76, 0.06)
	_pose(at + Vector3(2.45, 1.49, 0.86), at + Vector3(0, 0.83, 0.07), 46)
	await _snap("shelf")


func _arches() -> void:
	Clock.now = Clock.DAY * 0.24
	var course: Dictionary = world.racing.courses[RaceCourses.ARCHES]
	var gate: Dictionary = course.gates[1]
	var from: Vector3 = course.gates[0].target
	var to: Vector3 = gate.target
	var light := OmniLight3D.new()
	world.add_child(light)
	light.position = from + Vector3(0, 1.3, 0)
	light.omni_range = 18.0
	light.light_energy = 1.75
	light.light_color = Color("b9f8ff")
	var doll := Node3D.new()
	world.add_child(doll)
	doll.position = from.lerp(to, 0.65)
	doll.look_at(to)
	WalnutModel.dress(doll)
	world.racing.preview(RaceCourses.ARCHES)
	_pose(from + Vector3(-2.6, 1.13, -3.35), to + Vector3(0.0, 0.30, 0.0), 54)
	await _snap("arches")


func _pose(at: Vector3, target: Vector3, fov: float) -> void:
	_cam.global_position = at
	_cam.look_at(target)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	me().teleport(at - Vector3.UP * Player.EYE)


func _snap(label: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := _folder.path_join(label + ".webp")
	var result := image.save_webp(path, true, 0.91)
	check(result == OK and image.get_size() == Vector2i(900, 600), "picture %s %s" % [label, image.get_size()])
