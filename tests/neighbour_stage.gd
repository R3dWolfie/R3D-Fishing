extends Bot

const Fixture := preload("res://tests/neighbour_fixture.gd")
const ROOM := Vector3i(1, 0, -15)

var _out := ""
var _group := "events"
var _cam := Camera3D.new()
var _fill := OmniLight3D.new()
var _n: Neighbours
var _detail: MeshInstance3D


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			_out = arg.trim_prefix("--out=")
		elif arg.begins_with("--group="):
			_group = arg.trim_prefix("--group=")
	if _out.is_empty():
		get_tree().quit(1)
		return
	seed(4179)
	await start()
	get_window().content_scale_size = Vector2i(900, 600)
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 2
	Settings.now.wildlife = true
	get_viewport().scaling_3d_scale = 1.0
	get_viewport().screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.clean = true
	world.clock.set_process(false)
	world.lurker.set_physics_process(false)
	world.me.set_physics_process(false)
	_n = world.neighbours
	_n.set_process(false)
	world.add_child(_cam)
	_cam.far = 610.0
	_cam.make_current()
	_fill.omni_range = 6.0
	_fill.light_color = Color("ffe1bc")
	_fill.light_energy = 0.46
	world.add_child(_fill)
	_decorate()
	await get_tree().physics_frame
	if _group == "events":
		await _events()
	elif _group.begins_with("portraits-"):
		for who: String in _group.trim_prefix("portraits-").split(","):
			var index := NeighbourPeople.PEOPLE.keys().find(who)
			if index >= 0:
				await _profiles(index, 1)
			else:
				check(false, "unknown portrait")
	else:
		var first := (_group.trim_prefix("profiles-").to_int() - 1) * 4
		await _profiles(clampi(first, 0, 12))
	Net.leave()
	await get_tree().process_frame
	finish()


func _decorate() -> void:
	var f := Fixture.new()
	f.room(ROOM, 2, true, 2)
	# A larger deck gives the house a shared porch and a place to sit by the fire.
	for x in range(-2, 2):
		for z in range(-17, -11):
			if x == 0 and z <= -10:
				continue
			if x == 1 and z in [-15, -14]:
				continue
			if x == 0 and z == -15:
				continue
			f.put("floor", Vector3i(x, 0, z))
	for z in range(-16, -11):
		f.put("rail", Vector3i(-2, 0, z), 2)
	for x in range(-2, 1):
		f.put("rail", Vector3i(x, 0, -17), 3)
		f.put("rail", Vector3i(x, 0, -12), 1)
	f.put("arch", Vector3i(-1, 0, -14), 3)
	f.put("rail", Vector3i(1, 0, -16), 3)
	f.prop("porch_swing", Vector3(-5.35, 1.3, -39.1), PI / 2)
	f.prop("campfire", Vector3(-3.6, 1.3, -41.1))
	f.prop("bench", Vector3(-5.55, 1.3, -41.7), -PI / 2)
	f.prop("stool", Vector3(-2.7, 1.3, -39.8))
	f.prop("stool", Vector3(-2.79, 1.3, -42.13))
	f.prop("stool", Vector3(-4.7, 1.3, -42.00))
	f.prop("flower_bed", Vector3(-5.9, 1.3, -44.8), PI / 2)
	f.prop("flower_bed", Vector3(3.6, 1.3, -46.84))
	f.prop("lamp", Vector3(-5.75, 1.3, -43.66), 0, {"on": true})
	f.prop("garden_light", Vector3(-5.1, 1.3, -38.35))
	f.prop("garden_light", Vector3(-1.55, 1.3, -39.35))
	f.prop("wall_lantern", Vector3(2.06, 1.3, -43.62), 0, {"on": true})
	f.prop("rug", Vector3(0.75, 1.3, -42.2), PI / 2, {"color": 2})
	f.prop("bunting", Vector3(2.87, 1.3, -40.55), PI / 2)
	f.prop("fireplace", Vector3(3.93, 1.3, -42), PI / 2, {"on": true})
	f.prop("table", Vector3(0.7, 1.3, -45.95))
	f.prop("vase", Vector3(0.68, 2.1, -46.10), 0, {"flower": "poppy"})
	f.prop("candle", Vector3(0.4, 2.10, -45.75))
	f.prop("aquarium", Vector3(-1.72, 1.3, -38.40), PI / 2)
	f.prop("neighbour_picture_briar", Vector3(2.75, 1.3, -46.21), 0.0)
	f.prop("neighbour_plan_fig", Vector3(1.0, 2.10, -45.87))
	for i in 3:
		var kind: String = ["carrot", "sunflower", "lavender"][i]
		var plots: Array = []
		for j in 6:
			plots.append(Garden.plant(kind, 0, 0.96 - 0.12 * (j % 3), 0.85))
		f.prop("planter", Vector3(-0.94 - 2.8 * i, 1.3, -47.22 + (i % 2) * 0.29), PI / 12, {"plots": plots, "rich": 1, "moisture": 0.65})
	for row: Array in f.rows:
		match String(row[1]):
			"wall": row[6] = {"color": 2}
			"roof": row[6] = {"color": 1}
			"door": row[6] = {"open": true, "color": 3}
	world.base.load_state(f.rows)
	_n.rooms.index()


func _events() -> void:
	Clock.now = Clock.DAY * 1.042
	var left := Vector3(11.3, 0.28, -56.0)
	var dock := Vector3(2.35, 0.28, -52.7)
	var row := NeighbourPose.make({"points": PackedVector3Array([left, dock]), "doors": {}},
		NeighbourPose.BOAT, 0, dock - left, 2.72)
	_n._receive(7, {"who": "reed", "mat": 0, "at": left, "plan": row, "parcel": "", "leaving": false})
	Clock.now += (dock - left).length() * 0.43 / 2.72
	var afloat: Vector3 = NeighbourPose.read(row).at
	_n.actors[7].rotation.y = atan2(left.x - dock.x, left.z - dock.z)
	_set_camera(afloat + Vector3(-2.15, 1.88, 3.55), afloat + Vector3(0.35, 0.51, -0.17), 47.0)
	await _snap("arrival")
	_clear_actors()
	Clock.now = Clock.DAY * 2.105
	var at := Vector3(-2.13, 1.3, -46.24)
	_actor(1, "briar", at, NeighbourPose.WATER, Vector3(-0.32, 0, -0.95))
	_actor(2, "fig", Vector3(0.63, 1.3, -44.62), NeighbourPose.ARRIVE, Vector3(-0.78, 0, -0.55))
	_actor(3, "dew", Vector3(-3.72, 1.3, -44.62), NeighbourPose.STRETCH, Vector3(-0.42, 0, -0.91))
	_set_camera(Vector3(-5.32, 3.51, -50.38), Vector3(-0.95, 2.02, -45.22), 53.0)
	await _snap("morning")
	_clear_actors()
	Clock.now = Clock.DAY * 2.698
	for arch: Base.Piece in _n.rooms.kinds.get("arch", []):
		arch.node.hide()
	for fire: Base.Piece in _n.rooms.kinds.get("campfire", []):
		fire.data.queue = ["campfire:grilled_fish"]
		fire.data.left = 4.9
		world.base._tell(fire)
	_actor(1, "sol", Vector3(-5.37, 1.46, -41.58), NeighbourPose.SIT, Vector3(0.96, 0, -0.24))
	_actor(2, "vesper", Vector3(-2.66, 1.44, -39.87), NeighbourPose.SIT, Vector3(-0.12, 0, -0.99))
	_actor(3, "kip", Vector3(-4.30, 1.3, -39.77), NeighbourPose.FIRE, Vector3(0.49, 0, -0.88))
	_actor(4, "tansy", Vector3(-4.77, 1.3, -42.03), NeighbourPose.FIRE, Vector3(0.96, 0, 0.04))
	_fill.light_energy = 0.31
	_set_camera(Vector3(-0.95, 3.50, -44.02), Vector3(-4.05, 2.12, -40.94), 49.0)
	await _snap("evening-fire")


func _profiles(start_at: int, count := 4) -> void:
	var names := NeighbourPeople.PEOPLE.keys()
	for i in range(start_at, start_at + count):
		_clear_actors()
		var who: String = names[i]
		for arch: Base.Piece in _n.rooms.kinds.get("arch", []):
			arch.node.visible = who not in ["vesper", "wisp", "dew", "stamp", "kip", "mica", "tansy"]
		for tank: Base.Piece in _n.rooms.kinds.get("aquarium", []):
			tank.node.visible = who not in ["stamp", "tansy"]
		for swing: Base.Piece in _n.rooms.kinds.get("porch_swing", []):
			swing.node.visible = who != "tansy"
		Clock.now = Clock.DAY * (2.19 + (i % 3) * 0.027)
		var at := Vector3(-2.67, 1.30, -45.25)
		var camera := at + Vector3(1.35, 1.34, -3.20)
		var job := NeighbourPose.WAIT
		var lens := 40.0
		var keepsake := false
		match who:
			"briar":
				job = NeighbourPose.WATER
				at = Vector3(-2.28, 1.30, -46.10)
				camera = at + Vector3(1.43, 1.36, -3.45)
			"fig", "sol", "nell":
				at = Vector3(0.82, 1.30, -43.12)
				camera = at + Vector3(-0.76, 1.21, 3.55)
				keepsake = true
			"reed", "pike":
				at = Vector3(0.70, 1.30, -56.35 if who == "reed" else -55.27)
				camera = at + Vector3(2.41, 1.27, -2.6 if who == "reed" else 2.55)
				job = NeighbourPose.FISH
				lens = 42.0
			"vesper", "wisp":
				Clock.now = Clock.DAY * 2.713
				at = Vector3(-4.85, 1.3, -43.15 if who == "vesper" else -43.63)
				camera = at + Vector3(2.96, 1.28, -2.15)
				job = NeighbourPose.FIRE
				keepsake = true
			"stamp", "tansy":
				at = Vector3(-0.83, 1.30, -42.19) if who == "stamp" else Vector3(-4.46, 1.30, -39.17)
				camera = at + (Vector3(-1.68, 1.31, 3.02) if who == "stamp" else Vector3(-1.45, 1.29, -3.02))
				job = NeighbourPose.ARRIVE if who == "stamp" else NeighbourPose.WAIT
				keepsake = who == "tansy"
			"dew":
				at = Vector3(-4.95, 1.30, -46.34)
				camera = at + Vector3(2.19, 1.36, -2.65)
				keepsake = true
			"dune", "brine":
				at = Vector3(2.35, 1.3, -25.1)
				if who == "brine":
					at += Vector3(-4.1, 0, -1.35)
				at.y = world.terrain.height(at.x, at.z)
				camera = at + Vector3(1.45 if who == "dune" else -1.38, 1.30, 3.1)
				keepsake = true
			"kip", "mica":
				Clock.now = Clock.DAY * 2.659
				at = Vector3(-3.45, 1.30, -40.18)
				camera = at + Vector3(2.36, 1.24, -2.58)
				job = NeighbourPose.FIRE
				keepsake = true
			"brisk":
				at = Vector3(-5.36, 1.30, -46.63)
				camera = at + Vector3(1.79, 1.68, 2.98)
				job = NeighbourPose.STRETCH
				keepsake = true
		var face := (camera - at).rotated(Vector3.UP, -0.12 if i % 2 == 0 else 0.22)
		if who in ["pike", "reed"]:
			face = Vector3(1.0, 0, -0.38 if who == "reed" else 0.48)
		_actor(1, who, at, job, face)
		var floor_dir := (camera - at).slide(Vector3.UP).normalized()
		var beside := Vector3.UP.cross(floor_dir)
		var focus := at + Vector3.UP * (0.69 if job == NeighbourPose.FISH else 0.86)
		if keepsake:
			var stand_at := at + beside * (0.79 if i % 2 == 0 else -0.79) + floor_dir * 0.15
			_show_detail(who, stand_at, face)
			focus += (stand_at - at) * 0.13
		_fill.light_energy = 1.05 if Clock.is_night() else 0.32
		_set_camera(camera, focus, lens)
		await _snap(who)


func _show_detail(who: String, at: Vector3, face: Vector3) -> void:
	_detail = MeshInstance3D.new()
	_detail.mesh = Pieces.sample(NeighbourPeople.PLAN + who)
	_detail.material_override = Scenery.material()
	_detail.scale = Vector3.ONE * 1.28
	world.add_child(_detail)
	_detail.position = at
	_detail.rotation.y = atan2(face.x, face.z)


func _actor(id: int, who: String, at: Vector3, job: String, face: Vector3) -> void:
	_n._receive(id, {"who": who, "mat": 0, "at": at, "plan": NeighbourPose.still(at, job, 0, face),
		"parcel": "", "leaving": false})
	var actor: NeighbourActor = _n.actors[id]
	actor.rotation.y = atan2(-face.x, -face.z)
	actor.position = at
	actor.reset_physics_interpolation()


func _clear_actors() -> void:
	if is_instance_valid(_detail):
		_detail.queue_free()
	for id: int in _n.homes.keys():
		_n._receive(id, {})


func _set_camera(at: Vector3, look: Vector3, fov: float) -> void:
	_cam.position = at
	_cam.look_at(look)
	_cam.fov = fov
	_cam.reset_physics_interpolation()
	_fill.position = at.lerp(look, 0.36) + Vector3.UP * 0.13
	world.me.teleport(at)


func _snap(name_: String) -> void:
	for frame in 3:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := _out.path_join(name_ + ".webp")
	var error := image.save_webp(path, true, 0.91)
	if error == OK:
		print("PICTURE ", path, " ", image.get_size())
	else:
		check(false, "could not save %s (%s)" % [path, error_string(error)])
