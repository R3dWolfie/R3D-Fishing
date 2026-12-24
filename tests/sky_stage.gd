extends Bot
## Pictures of the Dandelion and the star pictures: tools/shots.sh /folder sky[:name,name]

var out := "/tmp"
var only := PackedStringArray()
var cam: Camera3D
var ship: Balloon
var dock: Base.Piece
var crew: Array[Critter] = []

const DAY := 9.0                        # a clear summer day
const HOME_SPOT := Vector2i(6, 3)


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--only="):
			only = arg.trim_prefix("--only=").split(",", false)
	seed(11)
	await start()
	Save.player_name = "Hazel"
	get_window().content_scale_size = Vector2i(900, 600)
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("thirst", 0.0)
	Net.set_rule("free_ideas", true)
	Net.set_rule("free_building", true)
	Net.set_rule("rain", 0.0)
	world.lurker.set_physics_process(false)
	Controls.clean = true
	Settings.now.tips = false
	Clock.now = Clock.DAY * (DAY + 0.3)
	cam = Camera3D.new()
	cam.fov = 60.0
	cam.far = Ocean.FAR
	world.add_child(cam)
	await wait(0.3)
	if any(["alone", "alone_low", "alone_in"]):
		await _alone()
	await _stars()
	if not only.is_empty() and Array(only).all(func(n: String) -> bool: return n.begins_with("star_")):
		finish()
		return
	if not only.is_empty() and Array(only).all(func(n: String) -> bool: return n.begins_with("alone")):
		finish()
		return
	if not await _dock():
		check(false, "found a place for the stage")
		finish()
		return
	await _at_home()
	await _up()
	await _eyes()
	await _map()
	await _on_the_way_down()
	await _windows()
	await _after_dark()
	if "speed" in only:
		await _speed()
	finish()


func wanted(title: String) -> bool:
	return only.is_empty() and title not in ["alone", "alone_low", "alone_in", "star_north", "star_card_new"] or title in only


func any(titles: Array) -> bool:
	return titles.any(wanted)


## A picture from one spot to another, in the balloon's space or in the world's.
func shoot(title: String, from: Vector3, to: Vector3, time: float, fov := 60.0, local := true, settle := 1.2, day := DAY) -> void:
	if not wanted(title):
		return
	Clock.now = Clock.DAY * (day + time)
	cam.fov = fov
	cam.make_current()
	var left := settle
	while left > 0.0:
		_place_cam(from, to, local)
		_friends_stay()
		await get_tree().process_frame
		left -= get_process_delta_time()
	_place_cam(from, to, local)
	await _take(title)


func _take(title: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/sky_%s.png" % [out, title])
	print("took ", title)


func _place_cam(from: Vector3, to: Vector3, local: bool) -> void:
	var space := ship.global_transform if local and ship != null else Transform3D.IDENTITY
	cam.look_at_from_position(space * from, space * to, Vector3.UP if absf((to - from).normalized().y) < 0.98 else Vector3.FORWARD)


## Animals in the basket: [animal, place, turn, hat].
func friends(list: Array) -> void:
	for f: Critter in crew:
		f.queue_free()
	crew.clear()
	for pose: Array in list:
		var f := Critter.new()
		f.look = Wardrobe.of_animal(pose[0])
		if pose.size() > 3:
			f.look.wear = {"hat": [pose[3], 1]}
		world.add_child(f)
		f.set_meta("at", pose[1])
		f.set_meta("turn", pose[2])
		crew.append(f)
	_friends_stay()


func _friends_stay() -> void:
	for f: Critter in crew:
		var pose := ship.deck_pose(f.get_meta("at"), true)
		pose.basis = pose.basis * Basis(Vector3.UP, float(f.get_meta("turn")))
		f.global_transform = pose


func four() -> void:
	friends([["fox", BalloonModel.SEATS[0], 0.0], ["rabbit", BalloonModel.SEATS[1], -PI / 2], ["dog", BalloonModel.SEATS[2], PI / 2], ["cat", BalloonModel.SEATS[3], PI, "straw_hat"]])


## The star pictures: bare eyes, through the telescope, on the wall, from a blanket.
func _stars() -> void:
	if not any(["star_bare", "star_scope", "star_look", "star_found", "star_name", "star_card", "star_card_new", "star_blanket", "star_day", "star_fall", "star_north"]):
		return
	Clock.now = Clock.DAY * 3.80
	Save.stars.found = []
	me().teleport(Vector3(1.0, 1.4, -57.0))
	world.base._add(9400, StarScope.KIND, Vector3i.ZERO, 0, Vector3(0.0, 1.3, -59.0), 0.0, {}, false)
	await wait(0.4)
	var scope: Base.Piece = world.base.pieces[9400]
	var up := world.stars.still_up()
	up = PackedInt32Array(Array(up).filter(func(i: int) -> bool: return StarSky.where(i).z > 0.0 and StarSky.where(i).y < 0.8))
	print("up: ", ", ".join(Array(up).map(func(i: int) -> String: return "%s %s" % [StarData.PICTURES[i].id, StarSky.where(i).snappedf(0.01)])))
	var i := up[0]
	var watcher := Critter.new()
	watcher.look = Wardrobe.of_animal("fox")
	world.add_child(watcher)
	watcher.global_transform = Transform3D(Basis(Vector3.UP, PI), Vector3(0, 1.3, -59.75))
	watcher.head.rotation.x = 0.35
	await shoot("star_scope", Vector3(-1.9, 2.0, -57.2), Vector3(0, 2.1, -59.2), 0.80, 58.0, false, 1.0, 3.0)
	watcher.queue_free()
	Controls.clean = false
	me().camera.make_current()
	me().teleport(Vector3(0, 1.4, -59.8))
	await wait(0.3)
	if wanted("star_bare"):
		_look(StarSky.where(i))
		await wait(0.8)
		await _take("star_bare")
	if wanted("star_day"):
		Clock.now = Clock.DAY * 3.3
		await wait(0.5)
		world.stars.look_through(scope.parts.tube, 9400)
		_look(Vector3(-0.99, 0.01, 0.10))
		await wait(1.5)
		await _take("star_day")
		world.stars.step_back()
		Clock.now = Clock.DAY * 3.80
		await wait(0.8)
	if any(["star_look", "star_found", "star_name", "star_window"]):
		world.stars.look_through(scope.parts.tube, 9400)
		_look((StarSky.where(i) + Vector3(0.10, 0.03, 0)).normalized())
		await wait(1.2)
		if wanted("star_look"):
			await _take("star_look")
		_look(StarSky.where(i))
		await wait(3.2)
		await _take("star_found")
		var n := StarData.first(i) + 2
		world.stars.names[n] = {"name": "Aunt Ottilie", "by": "Moss", "day": 2, "token": "x"}
		world.stars.names[StarData.first(i) + 1] = {"name": "Pebble", "by": "Hazel", "day": 2, "token": "x"}
		_look(StarData.turn() * (StarData.named()[n][0] as Vector3))
		await wait(5.0)
		await _take("star_name")
		main.hud.panels.open("star", n + 3)
		await wait(0.6)
		await _take("star_window")
		main.hud.panels.close()
		await wait(0.3)
		world.stars.step_back()
		await wait(0.6)
	if wanted("star_menu"):
		main.hud.panels.tab = "Garden"
		main.hud.panels.open("build", 0)
		await wait(0.6)
		main.hud.panels._scroll.scroll_vertical = 2000
		await _take("star_menu")
		main.hud.panels.close()
		await wait(0.3)
	Save.stars.found = Array(up).map(func(k: int) -> String: return StarData.PICTURES[k].id) + ["turtle"]
	world.stars._show_found()
	Controls.clean = true
	if wanted("star_blanket"):
		var at := Vector3(10, world.terrain.height(10, -26), -26)
		world.base._add(9401, Picnic.KIND, Vector3i.ZERO, 0, at, 0.35, {}, false)
		var two: Array[Critter] = []
		for k in 2:
			var c := Critter.new()
			c.look = Wardrobe.of_animal(["rabbit", "fox"][k])
			c.sitting = true
			c.recline = 1.0
			world.add_child(c)
			c.global_transform = Transform3D(Basis(Vector3.UP, 0.35 + PI), at + Picnic.seat(world.base.pieces[9401], -Picnic.SIDE + Picnic.SIDE * 2.0 * k) + Vector3.UP * 0.0)
			c.head.rotation.x = 0.45
			two.append(c)
		await shoot("star_blanket", at + Vector3(1.4, 1.0, -4.6), at + Vector3(-0.4, 2.7, 3.0), 0.80, 74.0, false, 1.2, 3.0)
		for c in two:
			c.queue_free()
	if any(["star_card", "star_card_new"]):
		for piece: Array in [["floor", 0], ["wall", 0]]:
			world.base._add(9410 + ["floor", "wall"].find(piece[0]), piece[0], Vector3i(2, 0, -14), 0, Vector3.ZERO, 0.0, {}, false)
		world.base._add(9420, StarCard.KIND, Vector3i.ZERO, 0, Vector3(7.375, 2.35, -42.0), PI * 1.5, {"found": 0b010110110111}, false)
		await shoot("star_card", Vector3(6.35, 2.66, -42.1), Vector3(7.5, 2.63, -42.0), 0.35, 50.0, false, 0.8)
	if wanted("star_fall"):
		var slot := 80
		while not (Weather._roll(slot, 92) < 0.65 and fposmod((slot + 0.5) * StarSky.FALLING / Clock.DAY, 1.0) > 0.76 and fposmod((slot + 0.5) * StarSky.FALLING / Clock.DAY, 1.0) < 0.95):
			slot += 1
		var when := slot * StarSky.FALLING + 6.0 + 20.0 * Weather._roll(slot, 91) + 0.55
		var to := StarData.spot(Weather._roll(slot, 93), 26.0 + 34.0 * Weather._roll(slot, 94))
		cam.fov = 70.0
		cam.make_current()
		cam.look_at_from_position(Vector3(0, 3, -59), Vector3(0, 3, -59) + to)
		for k in 12:
			Clock.now = when - 0.05
			await get_tree().process_frame
		Clock.now = when
		await _take("star_fall")
	await shoot("star_north", Vector3(0, 2.8, -61), Vector3(0, 9.5, -72), 0.80, 74.0, false, 0.8, 3.0)


func _look(to: Vector3) -> void:
	me().yaw = atan2(-to.x, -to.z)
	me().pitch = asin(clampf(to.y, -1.0, 1.0))


## Only the model, for working on it.
func _alone() -> void:
	ship = world.shipyard._new_ship(900, Vector3(30, 22, -120), 0.4, Ship.BALLOON) as Balloon
	ship.title = "Dandelion"
	ship.look_finished()
	ship.crew[3] = 77
	four()
	await shoot("alone", Vector3(11, 7, -15), Vector3(0, 6.0, 0), 0.30, 48.0)
	await shoot("alone_low", Vector3(2.4, 2.3, -4.2), Vector3(0, 1.25, 0), 0.30, 52.0)
	friends([["fox", BalloonModel.SEATS[0], 0.0], ["rabbit", BalloonModel.SEATS[1], -PI / 2], ["dog", BalloonModel.SEATS[2], PI / 2]])
	await shoot("alone_in", Vector3(0.0, 1.5, 0.95), Vector3(0, 5.0, -0.6), 0.30, 78.0)
	friends([])
	ship.crew.fill(0)
	world.shipyard.ships.erase(900)
	ship.queue_free()
	ship = null


func _dock() -> bool:
	var spots: Array = []
	for x in range(-14, 15):
		for z in range(-14, 15):
			for y in 3:
				spots.append(Vector3i(x, y, z))
	spots.sort_custom(func(a: Vector3i, b: Vector3i) -> bool: return Vector2(a.x - HOME_SPOT.x, a.z + HOME_SPOT.y).length() < Vector2(b.x - HOME_SPOT.x, b.z + HOME_SPOT.y).length())
	for c: Vector3i in spots:
		if world.base.why_not(BalloonStage.KIND, c, 3).is_empty():
			me().teleport(Pieces.center(c) + Vector3(2.6, 1.2, 0))
			await wait(0.4)
			world.base.build(BalloonStage.KIND, c, 3, Vector3.ZERO, 0.0)
			await wait(0.4)
			dock = world.base.piece_in(Base.key(c, 1))
			if dock == null:
				return false
			world.shipyard.buy(dock.id, "build", {})
			await wait(0.3)
			ship = world.shipyard.moored(dock.id) as Balloon
			print("stage at %s, ground %.2f" % [Pieces.center(c), world.ground_at(Pieces.center(c))])
			return ship != null
	return false


func _at_home() -> void:
	for part: float in [0.35, 0.7]:
		ship.build_left = ship.spec.seconds * (1.0 - part)
		await shoot("fills_%d" % roundi(part * 100), Vector3(7, 3.4, 9), Vector3(0, 3.0, 0), 0.30, 55.0, true, 0.6)
	ship.build_left = 0.02
	await wait(0.4)
	await shoot("home", Vector3(9.5, 4.2, 13.0), Vector3(0, 5.2, 0), 0.30, 55.0)
	await shoot("stage", Vector3(3.4, 2.4, 4.4), Vector3(0, 0.6, 0), 0.30, 55.0)
	await shoot("stage_back", Vector3(-3.0, 1.9, 3.4), Vector3(0, 0.8, 0.4), 0.30, 55.0)


func fly(at: Vector3, heading := 0.0) -> void:
	world.shipyard._empty_cradle(ship)
	ship.berth = Ship.Berth.FREE
	world.shipyard._snap(ship, at, heading)
	ship.crew[3] = 77                    # so it hangs still
	ship.look_finished()


func _up() -> void:
	if not any(["friends", "over_home", "basket", "in_basket", "quilts"]):
		return
	fly(Vector3(6, 24, -52), 0.5)
	four()
	await wait(0.3)
	await shoot("friends", Vector3(3.4, 2.5, -4.6), Vector3(0, 1.5, 0), 0.30, 60.0)
	await shoot("basket", Vector3(-3.0, 1.0, -3.6), Vector3(0, 0.7, 0), 0.30, 55.0)
	await shoot("over_home", Vector3(-14, 5, -24), Vector3(0, 5.0, 0), 0.30, 58.0)
	friends([["fox", BalloonModel.SEATS[0], 0.0], ["rabbit", BalloonModel.SEATS[1], -PI / 2], ["dog", BalloonModel.SEATS[2], PI / 2]])
	await shoot("in_basket", Vector3(0.0, 1.55, 0.9), Vector3(0, 6.0, -1.4), 0.30, 78.0)
	if wanted("quilts"):
		friends([])
		var fleet: Array[Node3D] = []
		var looks: Array = [{"quilt": 1, "hull": 5, "trim": 1, "third": 11}, {"quilt": 2, "hull": 11, "trim": 18, "third": 12}, {"quilt": 3, "hull": 2, "trim": 7, "third": 9}, {"quilt": 4, "hull": 14, "trim": 1, "third": 13, "bunting": 1}, {"hull": 9, "trim": 10, "third": 7}]
		for i in looks.size():
			var other := world.shipyard._new_ship(910 + i, ship.global_position + Vector3(-26 + 11 * i, 2.0 * (i % 2), -16), 0.3, Ship.BALLOON) as Balloon
			other.looks = looks[i]
			other.crew[3] = 77
			other.look_finished()
			fleet.append(other)
		ship.visible = false
		await shoot("quilts", ship.global_position + Vector3(-4, 6, 16), ship.global_position + Vector3(-4, 6, -16), 0.30, 62.0, false)
		for i in fleet.size():
			world.shipyard.ships.erase(910 + i)
			fleet[i].queue_free()
		ship.visible = true


## Through our own eyes.
func eyes(title: String, seat: int, yaw: float, pitch: float, time: float, at := Vector3.INF, settle := 1.2) -> void:
	if not wanted(title):
		return
	Clock.now = Clock.DAY * (DAY + time)
	Controls.clean = false
	var peer := me().id
	ship.crew.fill(0)
	ship.crew[seat] = peer
	world.shipyard.riders[peer] = ship
	if seat != 3:
		ship.crew[3] = 77
	me().camera.make_current()
	await wait(0.3)
	if seat != 0 or at.is_finite():
		me().deck.stand(at if at.is_finite() else BalloonModel.SEATS[seat], ship)
	me().yaw = yaw
	me().pitch = pitch
	var left := settle
	while left > 0.0:
		_friends_stay()
		await get_tree().process_frame
		left -= get_process_delta_time()
	await _take(title)
	Controls.clean = true
	world.shipyard.riders.erase(peer)
	ship.crew.fill(0)
	ship.crew[3] = 77


func _eyes() -> void:
	if not any(["pilot", "pilot_down", "lean", "lean_friend", "passenger"]):
		return
	fly(Vector3(6, 34, -70), 0.0)
	friends([["rabbit", BalloonModel.SEATS[1], -PI / 2], ["dog", BalloonModel.SEATS[2], PI / 2]])
	await eyes("pilot", 0, 0.0, -0.10, 0.30)
	await eyes("pilot_down", 0, 0.2, -0.75, 0.30)
	await eyes("passenger", 3, 0.3, 0.05, 0.30, Vector3(0.2, 0, 0.75))
	await eyes("lean", 1, PI, -1.25, 0.30, Vector3(0.0, 0, 1.0))


## Friends under a dandelion, a sandbag and a parcel on their way.
func _on_the_way_down() -> void:
	if not any(["seed", "seed_high", "drops", "net"]):
		return
	fly(Vector3(24, 24, -52), 0.5)
	four()
	var hopper := Critter.new()
	hopper.look = Wardrobe.of_animal("rabbit")
	world.add_child(hopper)
	hopper.global_position = Vector3(20, 9, -46)
	hopper.rotation.y = -0.5
	Aloft.hold_up(hopper)
	var puff := WalnutModel.mesh(world, Aloft.dandelion())
	puff.global_transform = hopper.global_transform * Transform3D(Basis(Vector3.BACK, -Aloft.TILT), Aloft.GRIP)
	await shoot("seed", Vector3(17.0, 9.6, -50.0), Vector3(20, 10.2, -46), 0.30, 50.0, false)
	await shoot("seed_high", Vector3(10.0, 12.0, -62.0), Vector3(21, 16, -48), 0.30, 58.0, false)
	if wanted("drops"):
		world.aloft._send_off("bag", hopper.global_position + Vector3(1.0, 1.2, -0.6), hopper.global_position + Vector3(1.0, 1.1, -0.6), 9.0, 0, 0)
		world.aloft._send_off("thing", hopper.global_position + Vector3(-0.9, 0.6, -0.6), hopper.global_position + Vector3(-0.9, 0.5, -0.6), 9.0, 0, 0, "poppy")
		world.aloft._send_off("note", hopper.global_position + Vector3(-0.2, 0.2, -1.5), hopper.global_position + Vector3(-0.2, 0.1, -1.5), 9.0, 0, 0)
		await shoot("drops", Vector3(17.6, 10.2, -50.0), Vector3(20, 10.0, -46), 0.30, 46.0, false, 0.5)
	hopper.queue_free()
	puff.queue_free()


## The dock's window, its looks, the idea and the note.
func _windows() -> void:
	if not any(["window", "window_looks", "window_idea", "window_note", "window_map"]):
		return
	if ship.berth != Ship.Berth.HELD:
		friends([])
		ship.crew.fill(0)
		world.shipyard._snap(ship, BalloonStage.held_at(dock), 0.0)
		world.shipyard._hold(ship, dock)
	me().teleport(ShipDock.control_at(dock) + Vector3(1.2, 0.6, 0))
	me().camera.make_current()
	Controls.clean = false
	Clock.now = Clock.DAY * (DAY + 0.3)
	await wait(0.6)
	for one: Array in [["window", "dock", dock.id], ["window_looks", "ship_looks", dock.id], ["window_note", "letter", me().id], ["window_map", "map", 0]]:
		if wanted(one[0]):
			main.hud.panels.open(one[1], one[2])
			await wait(1.2)
			await _take(one[0])
			main.hud.panels.close()
			await wait(0.3)
	if wanted("window_idea"):
		Net.set_rule("free_ideas", false)
		me().teleport(world.scenery.shop_spot + Vector3(0, 0.3, 0))
		await wait(0.6)
		main.hud.panels.open_idea("balloon")
		await wait(0.4)
		for box: Node in main.hud.panels.find_children("*", "ScrollContainer", true, false):
			(box as ScrollContainer).scroll_vertical = 640
		await wait(1.5)
		await _take("window_idea")
		main.hud.panels.close()
		Net.set_rule("free_ideas", true)
	Controls.clean = true


## What there is to draw and to think about, on the pier and from up there, with a big base.
func _speed() -> void:
	var n := 0
	for x in 14:
		for z in 14:
			for y in 2:
				var c := Vector3i(4 + x, y, -12 - z)
				world.base._add(20000 + n, "floor", c, 0, Vector3.ZERO, 0.0, {}, false)
				n += 1
				if (x * 5 + z * 3 + y) % 4 == 0:
					world.base._add(20000 + n, ["wall", "window", "round_window"][n % 3], c, n % 2, Vector3.ZERO, 0.0, {}, false)
					n += 1
				if (x + z) % 3 == 0:
					world.base._add(20000 + n, ["lamp", "pot", "chair", "table", "chest", "planter"][n % 6], c, 0, Pieces.center(c), 0.0, {}, false)
					n += 1
	print("base of %d pieces" % n)
	await wait(1.0)
	fly(Vector3(30, 74, 10), 0.0)
	var peer := me().id
	for where: Array in [["on the pier", Vector3(0, 1.4, -58), Vector3(30, 3, -50), false], ["up high", Vector3.ZERO, Vector3(30, 0, -60), true], ["up high, whole map", Vector3.ZERO, Vector3(-200, 0, -40), true]]:
		if where[3]:
			ship.crew.fill(0)
			ship.crew[1] = peer
			world.shipyard.riders[peer] = ship
			await wait(0.3)
			me().deck.stand(Vector3(0, 0, -1.1), ship)
		else:
			me().teleport(where[1])
		me().camera.make_current()
		await wait(1.5)
		face(where[2])
		await wait(0.6)
		var cpu := 0.0
		var phys := 0.0
		for i in 40:
			await get_tree().process_frame
			cpu += Performance.get_monitor(Performance.TIME_PROCESS)
			phys += Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)
		var rid := get_viewport().get_viewport_rid()
		print("SPEED %s: %d draws, %d objects, %d thousand triangles, scripts %.2f ms, physics %.2f ms, farther %.1f" % [where[0],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000, cpu / 40.0 * 1000.0, phys / 40.0 * 1000.0, Settings.farther])
		await _take("speed_%s" % where[0].replace(" ", "_").replace(",", ""))


## Everything from up there, from a few sides.
func _map() -> void:
	friends([])
	if any(["map_home", "map_south", "map_west", "map_east", "map_north", "map_edge", "map_steep", "map_light", "map_corner"]):
		Settings.farther = Aloft.FAR         # as it is for whoever is up there
		for node in get_tree().get_nodes_in_group("far_off"):
			Settings._reach(node)
	var views := {
		"map_home": [Vector3(40, 74, 90), Vector3(-10, 0, -20)], "map_south": [Vector3(0, 74, 20), Vector3(40, 0, 300)],
		"map_west": [Vector3(-60, 74, 10), Vector3(-300, 0, -40)], "map_east": [Vector3(60, 74, 0), Vector3(330, 0, -60)],
		"map_north": [Vector3(0, 74, -60), Vector3(0, 0, -400)], "map_edge": [Vector3(0, 74, 380), Vector3(0, 0, 900)],
		"map_steep": [Vector3(0, 74, -14), Vector3(0, 0, -15)], "map_light": [Vector3(-190, 46, 20), Vector3(-290, 10, -30)],
		"map_corner": [Vector3(300, 74, -300), Vector3(700, 0, -700)],
	}
	for title: String in views:
		await shoot(title, views[title][0], views[title][1], 0.30, 70.0, false, 0.8)


func _after_dark() -> void:
	if wanted("basket_stars"):
		fly(Vector3(6, 44, -72), 0.0)
		Clock.now = Clock.DAY * 3.8
		Save.stars.found = StarData.PICTURES.map(func(p: Dictionary) -> String: return p.id)
		world.stars._show_found()
		friends([["rabbit", Vector3(-0.55, 0, 0.75), PI - 0.2], ["dog", Vector3(0.62, 0, 0.70), PI + 0.3]])
		for f in crew:
			f.head.rotation.x = 0.4
		await shoot("basket_stars", Vector3(0.0, 1.45, -1.0), Vector3(0.0, 2.35, 1.6), 0.80, 78.0, true, 1.2, 3.0)
	if not any(["night", "night_far", "dusk", "night_in", "night_burn"]):
		return
	fly(Vector3(6, 24, -72), 0.5)
	four()
	ship.lamp = true
	ship.look_finished()
	await wait(0.3)
	await shoot("dusk", Vector3(-14, 2, -20), Vector3(0, 5.5, 0), 0.665, 55.0)
	await shoot("night", Vector3(10, 1, -15), Vector3(0, 5.5, 0), 0.80, 55.0)
	await shoot("night_far", Vector3(1.0, 2.9, -46.0), Vector3(5, 23, -72), 0.80, 62.0, false)
	if wanted("night_burn"):
		ship.crew[3] = 0
		ship.crew[0] = 77
		ship.motion = Vector3.UP * 2.5
		ship.set_physics_process(false)
		world.shipyard.set_physics_process(false)
		await shoot("night_burn", Vector3(10, 1, -15), Vector3(0, 5.5, 0), 0.80, 55.0)
		world.shipyard.set_physics_process(true)
		ship.motion = Vector3.ZERO
	friends([["fox", BalloonModel.SEATS[0], 0.0], ["rabbit", BalloonModel.SEATS[1], -PI / 2], ["dog", BalloonModel.SEATS[2], PI / 2]])
	await shoot("night_in", Vector3(0.0, 1.55, 0.9), Vector3(0, 6.0, -1.4), 0.80, 78.0)
