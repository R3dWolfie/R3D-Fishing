extends Bot
## Pictures of the Smoker Field and the Well, and of what comes from them.

const VIEWS := ["field", "chimney", "mittens", "crab", "stones", "rim", "lanterns", "lantern", "floor", "shell", "bucket", "lining", "home", "fish", "swimmer", "pilot", "limit", "map", "window", "dock", "lures", "log"]
var out := ""
var only := ""
var shot := Camera3D.new()
var lamp := OmniLight3D.new()      # a spot at the camera leaves square marks in the software renderer
var extra: Array[Node] = []
var ship: Ship
var house: Base.Piece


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
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	Clock.now = Clock.DAY * 3.4
	await wait(0.3)
	world.add_child(shot)
	shot.far = 400.0
	lamp.light_color = Color("fff1cf")
	lamp.omni_range = 16.0
	lamp.light_energy = 1.3
	lamp.position = Vector3(1.2, 1.4, 0.4)
	shot.add_child(lamp)
	for view: String in VIEWS:
		if only and view not in only.split(","):
			continue
		main.hud.set_process(false)
		main.hud._root.hide()
		main.hud.panels.close()
		Controls.clean = true
		lamp.show()
		me().hide()
		shot.make_current()
		await call("_" + view)
		for f in 6:
			await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var path := out.path_join(view + ".png")
		print("PICTURE  %s (%s)" % [path, error_string(picture.save_png(path))])
		for n in extra:
			n.queue_free()
		extra.clear()
	Net.leave()
	finish()


func _look(at: Vector3, to: Vector3, fov := 70.0) -> void:
	shot.position = at
	shot.look_at(to)
	shot.fov = fov
	# The player stands behind the camera, so what follows players is there too.
	me().set_physics_process(false)
	me().global_position = at + Vector3(0, -1.35, 0)
	me().under = true
	await wait(0.6)


## The chimney with the most room to look at it from this side.
func _best() -> Vector3:
	var best := world.deep.plumes[0]
	for p in world.deep.plumes.slice(0, 14):
		if absf(p.x - 250.0) + absf(p.z + 290.0) < absf(best.x - 250.0) + absf(best.z + 290.0):
			best = p
	return best


func _field() -> void:
	await _look(Vector3(236, -84, -268), Vector3(262, -99, -300), 75.0)


func _chimney() -> void:
	var p := _best()
	await _look(p + Vector3(9, -4.0, 10), p + Vector3(0, -1.5, 0), 65.0)


func _nearest(kind: String, to: Vector3) -> Vector3:
	var h := world.harvest
	var best := Vector3.INF
	for i in h.spots.size():
		if h.kinds[i] == kind and h.is_there(i) and h.spots[i].distance_to(to) < best.distance_to(to):
			best = h.spots[i]
	return best


## The nearest thing of a MultiMesh like this one that can be seen from close by, and from where.
func _seen(mesh: Mesh, near: Vector3, back: Vector3) -> Array:
	var best := [Vector3.INF, Vector3.ZERO]
	for node: Node in world.deep._smokers.get_children():
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm.mesh != mesh:
			continue
		for i in mm.instance_count:
			var at := mm.get_instance_transform(i).origin
			if at.distance_to(near) >= (best[0] as Vector3).distance_to(near):
				continue
			var from := _free_side(at, back)
			if from.is_finite():
				best = [at, from]
	return best


## Somewhere to look from without a chimney in between.
func _free_side(at: Vector3, back: Vector3) -> Vector3:
	for i in 12:
		var from := at + back.rotated(Vector3.UP, TAU * i / 12.0)
		var clear := true
		for step in 5:
			clear = clear and not world.deep._in_a_chimney(at.lerp(from, 0.35 + step * 0.2), 0.7)
		if clear and world.terrain.height(from.x, from.z) < from.y - 0.4:
			return from
	return Vector3.INF


func _mittens() -> void:
	var spot := _seen(DeepLooks.mittens(), Vector3(250, -99, -280), Vector3(0, 1.9, 5.2))
	await _look(spot[1], spot[0] + Vector3(0, 0.7, 0), 42.0)


## The shader walks the crabs, so work out where one of them is, the same way.
func _crab() -> void:
	for node: Node in world.deep._smokers.get_children():
		var mm := (node as MultiMeshInstance3D).multimesh
		if mm.mesh != DeepLooks.crab():
			continue
		for i in mm.instance_count:
			var c := mm.get_instance_custom_data(i)
			var beat := Clock.now * c.b * 0.16 + c.g * 13.0
			var a := c.g * TAU + (1.0 if c.a > 0.5 else -1.0) * (floorf(beat) + smoothstep(0.42, 1.0, fposmod(beat, 1.0))) * 0.55
			var at := mm.get_instance_transform(i).origin + Vector3(cos(a), 0, sin(a)) * c.r
			at.y = world.terrain.height(at.x, at.z)
			# From the chimney's side, where its face is.
			var from := at + Vector3(-cos(a), 0, -sin(a)).rotated(Vector3.UP, 0.9) * 1.9 + Vector3.UP * 0.9
			if world.deep._in_a_chimney(at, 0.1) or world.deep._in_a_chimney(from, 0.1) or fposmod(beat, 1.0) > 0.4:
				continue
			await _look(from, at + Vector3(0, 0.25, 0), 42.0)
			return


func _stones() -> void:
	var h := world.harvest
	for i in h.spots.size():
		if h.kinds[i] == DeepData.STONE:
			var from := _free_side(h.spots[i], Vector3(0, 1.5, 3.2))
			if from.is_finite():
				await _look(from, h.spots[i] + Vector3(0, 0.3, 0), 50.0)
				return


func _rim() -> void:
	await _look(Vector3(-20, -70, -352), Vector3(10, -118, -395), 75.0)


func _lanterns() -> void:
	await _look(Vector3(-6, -128, -382), Vector3(14, -122, -399), 75.0)


func _lantern() -> void:
	var best := 0
	for i in DeepSea.LANTERNS:
		if absf(world.deep.lantern_at(i).y + 130.0) < absf(world.deep.lantern_at(best).y + 130.0):
			best = i
	var at := world.deep.lantern_at(best)
	# From in front of its sleeping face, by the sum in deep_lantern.gdshader.
	var m := world.deep._mine[best]
	var own := m.z * 6.283 + m.x * 40.0
	var a := own + 0.5 * sin(Clock.now * 0.13 + own) + 0.35
	await _look(at + Vector3(sin(a) * 3.0, 0.3, -cos(a) * 3.0), at + Vector3(0, -0.1, 0), 55.0)


func _floor() -> void:
	await _look(Vector3(1, -181.5, -383), Vector3(13, -187, -399), 72.0)


func _shell() -> void:
	var at := _nearest(DeepData.PEARL_NODE, Vector3(10, -187, -395))
	# Wait until it's wide open.
	while DeepData.shell_open(at) < 0.99:
		Clock.now += 0.25
	Clock.now += 1.5
	var to := (Vector3(10, 0, -395) - at) * Vector3(1, 0, 1)
	await _look(at + to.normalized() * 2.6 + Vector3(0.5, 1.6, 0), at + Vector3(0, 0.35, 0), 50.0)


func _bucket() -> void:
	var pose := world.deep.bucket_pose()
	await _look(pose * Vector3(-3.5, 1.6, -9.0), pose * Vector3(0, 0, 0), 60.0)


func _make_ship() -> void:
	if ship != null:
		return
	var yard := world.shipyard
	me().set_physics_process(true)
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.2)
	world.base.build(ShipDock.HOUSE, Vector3i(1, 0, -18), 2, Vector3.ZERO, 0.0)
	await wait(0.2)
	house = world.base.piece_in(Base.key(Vector3i(1, 0, -18), 1))
	yard.buy(house.id, "build", {})
	await wait(0.2)
	ship = yard.moored(house.id)
	ship.build_left = 0.05
	await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 3.0)
	ship.shell = true
	ship.hearth = true
	ship.lamp = true
	ship.look_finished()


func _afloat(at: Vector3, yaw := 0.0) -> void:
	await _make_ship()
	var yard := world.shipyard
	yard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	ship.diving = true
	yard._snap(ship, at, yaw)


func _lining() -> void:
	await _afloat(Vector3(6, -166, -383), 2.6)
	ship.set_physics_process(false)
	world.shipyard.set_physics_process(false)
	await _look(ship.position + Vector3(2.6, 0.6, 3.0), ship.position, 55.0)
	await wait(0.3)
	world.shipyard.set_physics_process(true)


func _home() -> void:
	lamp.hide()
	me().set_physics_process(true)
	me().teleport(Vector3(-20, 3, 6))
	await wait(0.3)
	var ground := Vector3(-18, 0, 4)
	Clock.now = Clock.DAY * 3.0 + Clock.DAY * 0.66
	var b := world.base
	for x in range(-7, -5):
		for z in range(0, 2):
			b._add(900 + (x + 8) * 4 + z, "floor", Vector3i(x, 1, z), 0, Vector3.ZERO, 0.0, {}, false)
	var at := Pieces.center(Vector3i(-7, 1, 0)) + Vector3(1.5, 0.0, 1.0)
	b._add(950, "warm_kettle", Vector3i.ZERO, 0, at + Vector3(0.8, 0, 0), 2.3, {}, false)
	b._add(951, "wish_lamp", Vector3i.ZERO, 0, at + Vector3(-0.7, 0, 0.1), 0.0, {}, false)
	await _look(at + Vector3(0.6, 1.6, 2.9), at + Vector3(0.1, 0.5, 0), 48.0)


func _fish() -> void:
	lamp.hide()
	var at := Vector3(0, -40, -100)
	for i in 2:
		var kind := FishDB.ids().find(["kettlefin", "wishpenny"][i])
		for j in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = FishMesh.get_mesh(kind)
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://shaders/fish.gdshader")
			mi.material_override = mat
			mi.position = at + Vector3(-0.75 + 1.5 * i, 0.45 - 0.95 * j, 0)
			mi.rotation = Vector3(0.0, PI / 2 + 0.55, 0.0)
			world.add_child(mi)
			FishMesh.animate(mi, kind)
			mi.set_instance_shader_parameter("split", float(j))
			extra.append(mi)
	for spot: Vector3 in [Vector3(2, 2, 4), Vector3(-3, 1, 3)]:
		var light := OmniLight3D.new()
		light.position = at + spot
		light.omni_range = 12.0
		light.light_energy = 3.0
		world.add_child(light)
		extra.append(light)
	await _look(at + Vector3(0, 0, 3.0), at, 45.0)


func _hud() -> void:
	main.hud._root.show()
	main.hud.set_process(true)
	Controls.clean = false
	me().show()
	me().camera.make_current()
	lamp.hide()


func _swimmer() -> void:
	Save.tank_level = 3
	Save.give({"rebreather": 1, "head_lamp": 1})
	me().set_physics_process(true)
	me().teleport(world.deep.plumes[3] + Vector3(7, -3.0, 6))
	me().lamp = true
	me().oxygen = 70.0
	face(world.deep.plumes[3])
	_hud()
	await wait(0.8)


func _pilot() -> void:
	await _afloat(Vector3(4, -150, -372), 0.1)
	me().set_physics_process(true)
	me().teleport(ship.position + Vector3(0, 0, 1.5))
	await wait(0.2)
	world.shipyard.order(ship.id, "board")
	await wait(0.4)
	me().pitch = -0.35
	_hud()
	await wait(0.6)


func _limit() -> void:
	await _pilot()
	ship.hearth = false
	world.shipyard._snap(ship, Vector3(4, -119, -372), 0.1)
	press("down")
	await wait(1.4)
	press("down", false)


func _paper() -> void:
	if ship != null and ship.rider(me().id) >= 0:
		world.shipyard.order(ship.id, "detach")
	me().set_physics_process(true)
	me().teleport(Vector3(0.67, 1.34, -54))
	await wait(0.4)
	_hud()


func _map() -> void:
	await _paper()
	world.goal._apply([true, true, true, false], false)
	main.hud.panels.open("map")
	await wait(0.2)


func _window() -> void:
	await _paper()
	world.goal._apply([true, true, false, false], false)
	main.hud.panels.open("goal")
	await wait(0.2)


func _dock() -> void:
	await _make_ship()
	await _paper()
	world.shipyard._hold(ship, house)
	Net.set_rule("free_building", false)
	Save.give({"warm_stone": 6, "copper": 9, "glass": 2})
	ship.hearth = false
	await wait(0.3)
	main.hud.panels.open("dock", house.id)
	await wait(0.2)


func _lures() -> void:
	await _paper()
	for id: String in Baits.LIST:
		Save.give({id: 1})
	main.hud.panels.open("rod")
	main.hud.panels._rod_tab = "Bait"
	main.hud.panels._show()
	await wait(0.2)


func _log() -> void:
	await _paper()
	for i in FishDB.LIST.size():
		Save.log_book[str(i)] = {"count": 1, "best": FishDB.LIST[i].weight.y * 0.6}
	main.hud.panels.open("log")
	await wait(0.3)
