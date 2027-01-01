extends Bot
## Pictures of the island cable: --out=/folder [--only=house,boat].

const Fixture := preload("res://tests/neighbour_fixture.gd")
const SCENES := ["house", "back", "boat", "floor", "post", "isles", "far", "thumb"]

var folder := ""
var only: PackedStringArray = []
var cam := Camera3D.new()
var c: IslandCable
var house := 0


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
		if arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",")
	seed(992)
	await start()
	Settings.now.window = "windowed"
	Settings.now.pause = 0
	Settings.now.pixels = 0
	Settings.now.shadows = 1
	Save.world_rules[0] = {"rain": 0, "hunger": 0.0, "thirst": 0.0}
	Net.play_solo()
	Controls.set_menu_open(false)
	await get_tree().physics_frame
	world.lurker.set_physics_process(false)
	c = world.island_cable
	world.add_child(cam)
	cam.far = 900.0
	for what: String in SCENES:
		if only.is_empty() or what in only:
			await call("_" + what)
	Net.leave()
	await get_tree().process_frame
	finish()


func _pose(from: Vector3, to: Vector3, wide := 58.0) -> void:
	cam.make_current()
	cam.fov = wide
	cam.look_at_from_position(from, to)


func _snap(label: String, settle := 0.9) -> void:
	await wait(settle)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(folder.path_join(label + ".png"))
	print("NOTE  %s, %d triangles, %d draws" % [label, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


func _p() -> Base.Piece:
	return world.base.pieces[house]


func _home(part: float, wired := []) -> void:
	world.shipyard.reset()
	c.reset()
	var f := Fixture.new()
	for z in range(-15, -10):
		for x in range(1, 6):
			f.put("floor", Vector3i(x, 0, z))
	house = f.prop(CableData.HOUSE, Vector3(6.4, 1.3, -37.0), 0.0, CableData.fresh(Cafe.my_key(), "Hazel").merged({"tin": {Cafe.my_key(): 340}, "last": {"sum": 212, "isles": 3}}, true))
	f.prop("turbine", Vector3(10.0, 1.3, -40.0))
	f.prop("granny_jar", Vector3(3.4, 1.3, -40.0), 0.0, {"sparks": 3000.0})
	f.prop("turbine", Vector3(13.0, 1.3, -38.5))
	Clock.now = Clock.DAY * (3.0 + part)
	world.base.load_state(f.rows)
	_p().data.day = Clock.day()
	for isle: int in wired:
		_wire(isle)
	world.base._tell(_p())
	me().teleport(Vector3(6.4, 1.4, -34.2))
	await wait(0.6)


func _wire(isle: int) -> void:
	var end := c.post_at(isle)
	_p().data.lines[isle] = CableData.line(PackedVector2Array([Vector2(6.4, -37), Vector2(5.5, -66), Vector2(20, -80), Vector2(end.x - 4, end.z + 14), Vector2(end.x, end.z)]), "")
	_p().data.lines[isle].jar = CableData.WANTS[isle] * (0.9 - 0.15 * isle)
	_p().data.order.append(isle)


func _house() -> void:
	await _home(0.3, [0, 1, 4])
	_pose(Vector3(7.6, 2.9, -33.6), Vector3(6.4, 2.1, -37.0), 44.0)
	await _snap("house-day", 2.6)
	_pose(Vector3(3.9, 2.7, -39.6), Vector3(6.6, 2.0, -37.0), 46.0)
	await _snap("house-back")
	me().camera.make_current()
	face(_p().pos + Vector3.UP * 0.8)
	await _snap("house-prompt")
	Clock.now = Clock.DAY * 3.75
	_pose(Vector3(7.6, 2.9, -33.6), Vector3(6.4, 2.1, -37.0), 44.0)
	await _snap("house-night", 2.6)


func _back() -> void:
	await _home(0.3)
	c.ask("drum")
	me().teleport(Vector3(7.5, 1.4, -42.0))
	await wait(0.5)
	# Somebody else's back is what we see, so we look at our own shadow body from outside.
	me().yaw = 2.4
	_pose(me().global_position + Vector3(2.2, 1.9, -1.2), me().global_position + Vector3.UP * 0.8, 50.0)
	await _snap("back")
	me().teleport(Vector3(9.0, 1.4, -62.0))
	await wait(0.4)
	_p().data.lay.who = 0
	_p().data.lay.at = Vector3(6.0, 0, -72.0)
	world.base._tell(_p())
	_pose(Vector3(8.6, 1.5, -69.0), Vector3(6.0, 0.3, -72.0), 52.0)
	await _snap("afloat")


func _boat() -> void:
	for kind: String in [Ship.ACORN, Ship.WALNUT, Ship.HAZELNUT, Ship.WILLOW, Ship.COCONUT]:
		if not only.is_empty() and OS.get_environment("KIND") not in ["", kind]:
			continue
		await _home(0.25)
		c.ask("drum")
		await wait(0.3)
		var yard := world.shipyard
		var ship := yard._new_ship(yard._next_id, Vector3(5.5, 0.0, -70.0), 2.2, kind)
		await wait(0.2)
		ship.crew[0] = 1
		yard.riders[1] = ship
		yard._new_helm(ship)
		yard._publish(ship)
		_p().data.lay.at = ship.global_position
		await wait(0.3)
		press("forward")
		await wait(4.0)
		var t := ship.global_transform
		_pose(t * Vector3(4.2, 3.0, 4.4), t * Vector3(0, 0.3, 0.8), 52.0)
		await _snap("boat-" + kind, 0.05)
		if kind == Ship.ACORN:
			me().camera.make_current()
			me().yaw = ship.rotation.y
			me().pitch = -0.25
			await _snap("boat-helm", 1.0)
			t = ship.global_transform
			_pose(t * Vector3(1.0, -1.2, 9.5), t * Vector3(0, -2.2, 1.0), 62.0)
			await _snap("boat-under", 0.05)
		press("forward", false)


func _floor() -> void:
	await _home(0.25, [4])
	c.sends = 5.0
	var way: PackedVector2Array = CableData.lines(_p())[4].way
	for i in 2:
		var spot := way[2].lerp(way[3], [0.06, 0.5][i])
		var on := SeaCable.on_ground(world, spot)
		var along := (way[3] - way[2]).normalized()
		_pose(on + Vector3(-along.x * 5.0 + 1.6, 2.6, -along.y * 5.0), on + Vector3(along.x * 3.0, 0, along.y * 3.0), 62.0)
		await _snap("floor-%d" % i, 2.6)


func _post() -> void:
	await _home(0.3, [4])
	for isle: int in [4, 1]:
		var at := c.post_at(isle)
		_pose(at + Vector3(2.2, 1.9, 2.4), at + Vector3.UP * 0.7, 46.0)
		await _snap("post-%d" % isle, 2.5)


func _isles() -> void:
	await _home(0.66, [0, 1, 2, 3, 4])
	for isle in 5:
		var site: IsleSite = world.isles.sites[isle]
		var center := Vector3(site.center.x, 0, site.center.y)
		me().teleport(center + Vector3(3, 2.0, 15))
		for other: int in CableData.lines(_p()):
			_p().data.lines[other].jar = CableData.WANTS[other]
		Clock.now = Clock.DAY * (4.75 + isle)
		await wait(7.5)
		_pose(center + Vector3(17, 6.5, 33), site.home.lerp(center, 0.4) + Vector3.UP * 1.6, 56.0)
		await _snap("isle-%d-night" % isle)
		var thing: Vector3 = [site.ground(IsleLights.THING[0]), site.home + Vector3(0, 2.4, 3.8), site.ground(IsleLights.THING[2]), site.ground(IsleLights.THING[3]), IsleLights.seat(site)][isle]
		_pose(thing + [Vector3(-1.2, 1.3, -1.9), Vector3(1.0, 0.4, 5.0), Vector3(3.0, 1.6, 3.6), Vector3(3.0, 1.6, 2.4), Vector3(3.2, 1.3, 3.0)][isle], thing + Vector3.UP * [0.6, 0.2, 1.4, 1.2, 0.8][isle], 54.0)
		await _snap("isle-%d-own" % isle)
		Clock.now = Clock.DAY * (5.3 + isle)
		await wait(3.0)
		_pose(center + Vector3(12, 5.5, 26), site.home.lerp(center, 0.4) + Vector3.UP * 1.4, 58.0)
		await _snap("isle-%d-day" % isle)


func _far() -> void:
	await _home(0.66, [0, 1, 2, 3, 4])
	Clock.now = Clock.DAY * 3.75
	await wait(7.0)
	me().camera.make_current()
	Controls.clean = true
	for isle in 5:
		var to := c.post_at(isle)
		var from: Vector3 = [Vector3(-20, 1.0, 0), Vector3(-15, 1.0, 30), Vector3(0, 1.0, 40), Vector3(20, 1.0, 0), Vector3(1.0, 1.3, -60)][isle]
		var out := Vector3(to.x - from.x, 0, to.z - from.z).normalized()
		for i in 60:                                   # down to the beach on that side
			if world.terrain.height(from.x + out.x, from.z + out.z) < 0.35:
				break
			from += out
		from.y = maxf(world.terrain.height(from.x, from.z), 0.9 if isle != 4 else 1.3) + 1.6
		_pose(from, to + Vector3.UP * 2.0, 65.0)
		await _snap("far-%d" % isle)
	Controls.clean = false


func _thumb() -> void:
	pass
