extends Bot

const SETS := ["shore", "drift", "chart", "treasure", "dig", "pot", "net", "glass"]
var out := ""
var only := ""
var cam := Camera3D.new()
var sea: SeaFinds
var stage: Node3D


func _ready() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=")
	if out.is_empty():
		check(false, "an output folder is required")
		finish()
		return
	seed(914)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pixels = 0
	Settings.now.shake = 0.0
	Settings.now.shadows = 1
	Settings.now.bubbles = true
	Settings.now.wildlife = true
	Net.play_solo()
	sea = world.finds
	world.clock.set_process(false)
	world.lurker.set_physics_process(false)
	world.shoal.set_physics_process(false)
	sea.set_physics_process(false)
	me().set_physics_process(false)
	me().hands.set_physics_process(false)
	me().visible = false
	Controls.clean = true
	world.add_child(cam)
	cam.far = 900.0
	cam.make_current()
	for name_: String in SETS:
		if only and name_ not in only.split(","):
			continue
		stage = Node3D.new()
		world.add_child(stage)
		match name_:
			"shore": _shore()
			"drift": _drift()
			"chart": _chart()
			"treasure": _treasure()
			"dig": _dig()
			"pot": _pot()
			"net": _net()
			"glass": _glass()
		await _snap(name_)
		stage.queue_free()
		for id: int in sea.records.keys():
			sea.remove(id)
		for index: int in sea.views._holes.keys():
			sea.views.dig(index, Vector3.INF, 0)
		await get_tree().process_frame
	Net.leave()
	await get_tree().process_frame
	finish()


func _shore() -> void:
	Clock.now = Clock.DAY * 0.142
	var at := Vector3(25.1, 0, -18.8)
	at.y = world.terrain.height(at.x, at.z)
	var id := sea.spawn_bottle(at, true, FindData.chart(3))
	var bottle: Node3D = sea.views._shown[id].body
	bottle.rotation = Vector3(-0.28, -0.68, -1.12)
	bottle.scale = Vector3.ONE * 1.27
	bottle.position.y = 0.12
	for row: Array in [[Vector2(0.48, 0.38), "sea_glass_fern"], [Vector2(-0.49, -0.18), "sea_glass_rose"],
		[Vector2(0.54, -0.46), "mermaid_purse"], [Vector2(-0.62, 0.52), "driftwood"], [Vector2(1.03, 0.20), "sea_glass_blue"]]:
		var offset: Vector2 = row[0]
		var item: String = row[1]
		var p := at + Vector3(offset.x, 0, offset.y)
		p.y = world.terrain.height(p.x, p.z)
		sea.add({"kind": "wash", "at": p, "item": item})
	_pose(at + Vector3(-0.22, 0.85, 2.30), at + Vector3(0.05, 0.11, 0.03), 42.0)


func _drift() -> void:
	Clock.now = Clock.DAY * 0.126
	var at := Vector3(4.8, 0, -44.2)
	var id := sea.spawn_bottle(at, false, FindData.chart(1))
	sea.views._shown[id].body.scale = Vector3.ONE * 1.18
	_pose(at + Vector3(1.07, 0.82, 1.65), at + Vector3.UP * 0.09, 39.0)


func _dig() -> void:
	Clock.now = Clock.DAY * 0.24
	var index := 3
	var at := sea.sites.points[index]
	sea.views.dig(index, at, 2)
	var shovel := FindLooks.mesh(Items.mesh_of("bucket"), stage, at + Vector3(0.92, 0.27, 0.28))
	shovel.rotation_degrees = Vector3(0, -36, 0)
	_pose(at + Vector3(0.68, 1.79, 2.60), at + Vector3(0.15, -0.03, 0.08), 41.0)


func _chart() -> void:
	var index := 0
	var at := sea.sites.points[index]
	Clock.now = Clock.DAY * 0.27
	_pose(at + Vector3(0.28, 1.58, 2.15), at + Vector3(-0.40, 0.1, -4.0), 59.0)
	var paper := FindPaper.new()
	paper.stage_paws = true
	cam.add_child(paper)
	paper.show_chart(sea, index, -1)
	paper._near = 1.0
	me().teleport(at + Vector3(7, 0.2, 13))
	paper.draw.player_at(me().global_position, me().yaw)
	stage.tree_exiting.connect(paper.queue_free)


func _treasure() -> void:
	Clock.now = Clock.DAY * 0.24
	var index := 14
	var at := sea.sites.points[index]
	var id := sea.add({"kind": "chest", "at": at, "spot": index, "chart": FindSites.BIG,
		"born": Clock.now - 2.0, "cost": {}})
	sea.views._shown[id].body.rotation.y = 0.25
	_pose(at + Vector3(1.48, 1.45, 2.85), at + Vector3.UP * 0.31, 43.0)


func _pot() -> void:
	Clock.now = Clock.DAY * 0.29
	var at := Vector3(-30.2, 0, -57.6)
	var floor := sea.gear.seabed(at)
	var pot := sea.gear.pot(at, floor, "fish", 0)
	pot["owner"] = sea._owner(1)
	pot.born = Clock.now - 25.0
	pot.ready = Clock.now - 4.0
	pot.catch = "crab"
	sea.add(pot)
	var extra := sea.gear.pot(at + Vector3(-1.70, 0, -1.4), floor + Vector3(-1.70, 0.32, -1.4), "weed", 1)
	extra["owner"] = sea._owner(1)
	extra.born = Clock.now - 9.0
	extra.ready = Clock.now + 8.0
	sea.add(extra)
	var light := OmniLight3D.new()
	light.light_color = Color("ffd0a5")
	light.light_energy = 0.85
	light.omni_range = 6.0
	stage.add_child(light)
	light.position = floor + Vector3(1.4, 1.7, 1.4)
	_pose(floor + Vector3(1.25, 1.05, 2.35), floor + Vector3(-0.17, 0.54, -0.09), 45.0)


func _net() -> void:
	Clock.now = Clock.DAY * 0.205
	var a := Vector3(7.8, 0, -46.0)
	var b := Vector3(13.9, 0, -46.0)
	var fish := [{"id": "sprat", "weight": 0.35, "u": 0.23, "y": -0.92},
		{"id": "sprat", "weight": 0.42, "u": 0.48, "y": -1.45},
		{"id": "lampion", "weight": 0.42, "u": 0.71, "y": -0.96}]
	sea.add({"kind": "net", "at": a, "end": b, "color": 2, "owner": sea._owner(1),
		"born": Clock.now - 18.0, "fish": fish})
	_pose(a.lerp(b, 0.48) + Vector3(0.4, -2.2, 6.4), a.lerp(b, 0.46) + Vector3(0, -0.86, 0), 61.0)


func _glass() -> void:
	Clock.now = Clock.DAY * 0.686
	var at := Vector3(0.35, 1.30, -42.5)
	for row: Array in [["sea_glass_lamp", at + Vector3(-0.68, 0, 0.08)], ["sea_glass_chime", at + Vector3(0.48, 0, -0.12)], ["tide_stool", at + Vector3(-0.55, 0, -1.12)]]:
		var p: Vector3 = row[1]
		var k := MeshKit.new()
		FindLooks.furniture(k, row[0])
		var m := FindLooks.mesh(k.commit(), stage, p)
		if row[0] == "sea_glass_chime":
			FindLooks.mesh(FindLooks.chime_pendants(), m).rotation.z = 0.034
		if row[0] == "sea_glass_lamp":
			world.base._glow(m, Vector3(0, 0.67, 0.19), Color("ffcf8b"), 4.7, 1.05)
	_pose(at + Vector3(0.34, 1.17, 3.12), at + Vector3(-0.13, 0.57, 0), 44.0)


func _pose(at: Vector3, target: Vector3, fov: float) -> void:
	cam.position = at
	cam.look_at(target)
	cam.fov = fov
	cam.reset_physics_interpolation()
	sea.views._after = 0.0


func _snap(name_: String) -> void:
	for _i in 4:
		await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	var path := out.path_join(name_ + ".webp")
	var err := image.save_webp(path, true, 0.92)
	if err == OK:
		print("PICTURE ", path, " ", image.get_size())
	else:
		check(false, "could not save %s (%s)" % [path, error_string(err)])
