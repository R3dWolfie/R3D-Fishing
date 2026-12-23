extends Bot
## Pictures of the Hazelnut, its branch and the fittings, for docs/subs.

const VIEWS := ["front", "back", "side", "dock", "under", "turn", "leap", "seat", "fitted", "walnut", "build", "bench", "window", "workbench", "echo", "air", "items", "branch", "behind", "tools", "turn2", "turn3", "leap2", "walnut_turn", "walnut_turn2", "all_nut", "all_walnut", "all_nut2", "all_walnut2"]
const SEA := Vector3(22, 0, -86)
var out := ""
var only := ""
var shot := Camera3D.new()
var ship: Ship
var branch: Base.Piece
var folk: Array[Critter] = []
var riders: Array = []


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
	Save.player_name = "Hazel"
	Net.play_solo()
	Net.set_rule("scary", false)
	Net.set_rule("hunger", 0.0)
	Net.set_rule("free_building", true)
	world.lurker.set_physics_process(false)
	world.clock.set_process(false)
	Clock.now = Clock.DAY * 0.30
	await wait(0.3)
	me().teleport(Vector3(0.67, 1.34, -54))
	print("BUILD  ", world.base.build(ShipDock.HAZEL, Vector3i(1, 0, -18), 2, Vector3.ZERO, 0.0))
	await wait(0.3)
	branch = world.base.piece_in(Base.key(Vector3i(1, 0, -18), 1))
	world.shipyard.buy(branch.id, "build", {})
	await wait(0.2)
	ship = world.shipyard.moored(branch.id)
	ship.build_left = 0.05
	await until(func() -> bool: return ship.berth == Ship.Berth.HELD, 3.0)
	world.add_child(shot)
	shot.far = 400.0
	for view: String in VIEWS:
		if only and view not in only.split(","):
			continue
		_quiet(true)
		await call("_" + view)
		for f in 4:
			await RenderingServer.frame_post_draw
		var picture := get_viewport().get_texture().get_image()
		var path := out.path_join(view + ".webp")
		print("PICTURE  %s (%s)" % [path, error_string(picture.save_webp(path, true, 0.92))])
		picture.save_png(out.path_join(view + ".png"))
		main.hud.panels.close()
		for c: Critter in folk:
			c.queue_free()
		folk.clear()
		riders.clear()
	Net.leave()
	finish()


func _quiet(on: bool) -> void:
	me().visible = not on
	main.hud.set_process(not on)
	main.hud._root.visible = not on
	Controls.clean = on
	if on:
		shot.make_current()
	else:
		me().camera.make_current()


func _afloat(on: Ship, at: Vector3, yaw := 0.0, moving := Vector3.ZERO, spin := 0.0) -> void:
	var yard := world.shipyard
	yard.set_physics_process(false)
	for other: Ship in yard.ships.values():
		if other != on and other.berth == Ship.Berth.FREE:
			yard._snap(other, SEA + Vector3(60, -20, 40), 0.0)
	if on.dock != 0:
		yard._empty_cradle(on)
	on.berth = Ship.Berth.FREE
	on.diving = at.y < -1.0
	if at.y > -0.5:
		at.y = Ocean.height(at.x, at.z) - Ship.FLOAT_SET + at.y
	yard._snap(on, at, yaw)
	on.look_finished()
	for f in 40:
		on.motion = moving
		on.spin = spin
		on.global_position = at
		await get_tree().process_frame


func _look(from: Vector3, toward: Vector3, fov := 45.0) -> void:
	shot.global_position = from
	shot.look_at(toward)
	shot.fov = fov
	shot.make_current()


## Somebody made up, in a seat.
func _sit(on: Ship, seat: int, who: String) -> Critter:
	var c := Critter.new()
	c.look = Wardrobe.of_animal(who)
	world.add_child(c)
	folk.append(c)
	riders.append([c, on, seat])
	SubSnug.settle(c, on, seat, on.rotation.y, 0.0)
	return c


func _process(_delta: float) -> void:
	for row: Array in riders:
		if is_instance_valid(row[0]):
			SubSnug.settle(row[0], row[1], row[2], row[1].rotation.y, 0.0)


func _front() -> void:
	await _afloat(ship, SEA, 0.35)
	_sit(ship, 0, "fox")
	await wait(0.4)
	_look(ship.global_transform * Vector3(-1.5, 1.15, -3.3), ship.global_position + Vector3.UP * 0.28, 42.0)


func _side() -> void:
	await _afloat(ship, SEA, 0.35)
	_sit(ship, 0, "fox")
	_sit(ship, 1, "rabbit")
	await wait(0.3)
	_look(ship.global_transform * Vector3(3.9, 0.9, 0.3), ship.global_position + Vector3.UP * 0.35, 42.0)


func _back() -> void:
	await _afloat(ship, SEA, 0.35)
	_sit(ship, 0, "fox")
	_look(ship.global_transform * Vector3(2.0, 1.7, 3.3), ship.global_position + Vector3.UP * 0.3, 42.0)


func _home(on: Ship, dock: Base.Piece) -> void:
	var yard := world.shipyard
	yard.set_physics_process(true)
	for peer in on.crew.size():
		on.crew[peer] = 0
	yard._snap(on, ShipDock.held_at(dock), yard._yaw_of(dock))
	yard._hold(on, dock)
	on.look_finished()
	await wait(0.4)


func _dock() -> void:
	await _home(ship, branch)
	_look(branch.at() + ShipDock.turn(branch) * Vector3(3.6, 1.9, 4.4), branch.at() + Vector3.UP * 1.05, 45.0)


func _branch() -> void:
	await _afloat(ship, SEA, 0.35)
	_look(branch.at() + ShipDock.turn(branch) * Vector3(3.4, 2.4, 4.2), branch.at() + Vector3.UP * 1.05, 48.0)


func _under() -> void:
	ship.lamp = true
	await _afloat(ship, SEA + Vector3(0, -6.0, 0), 0.5, Basis(Vector3.UP, 0.5) * Vector3(0, 0, -5.0))
	_sit(ship, 0, "fox")
	var friend := _sit(ship, 1, "rabbit")
	friend.swimming = true
	await wait(0.3)
	_look(ship.global_transform * Vector3(-2.6, 0.4, -2.6), ship.global_position + Vector3.UP * 0.2, 48.0)


## Somebody dressed up: an animal, and what they wear.
func _who(animal: String, wear := {}) -> Dictionary:
	var look := Wardrobe.of_animal(animal)
	look.wear = wear
	return look


func _turning(side: float, from: Vector3, driver: Dictionary, friend := {}) -> void:
	ship.lamp = true
	_sit(ship, 0, "fox").dress(driver)
	if friend:
		_sit(ship, 1, "rabbit").dress(friend)
	await _afloat(ship, SEA, 0.35, Basis(Vector3.UP, 0.35) * Vector3(0, 0, -6.0), 2.2 * side)
	_look(ship.global_transform * from, ship.global_position + Vector3.UP * 0.3, 38.0)


func _turn() -> void:
	await _turning(1.0, Vector3(1.4, 1.2, -4.0), _who("fox"), _who("cat", {"neck": ["scarf", 10]}))


func _turn2() -> void:
	await _turning(-1.0, Vector3(-1.6, 1.9, -3.4), _who("rabbit", {"hat": ["witch_hat", 6]}), _who("lion"))


func _turn3() -> void:
	await _turning(-1.0, Vector3(3.2, 1.3, 2.9), _who("dragon", {"hat": ["straw_hat", 10]}), _who("rabbit", {"back": ["backpack", 12]}))


func _leaping(up: float, from: Vector3, driver: Dictionary, friend := {}) -> void:
	ship.lamp = true
	ship.aloft = true
	_sit(ship, 0, "fox").dress(driver)
	if friend:
		_sit(ship, 1, "rabbit").dress(friend)
	await _afloat(ship, SEA + Vector3(0, 1.15, 0), 0.35, Basis(Vector3.UP, 0.35) * Vector3(0, up, -6.0))
	ship.outfit.splash()
	_look(ship.global_transform * from, ship.global_position + Vector3.UP * 0.25, 40.0)
	await wait(0.2)
	ship.aloft = false


func _leap() -> void:
	await _leaping(4.6, Vector3(-3.2, 1.9, -2.0), _who("rabbit"), _who("fox"))


func _leap2() -> void:
	await _leaping(-4.6, Vector3(3.6, 0.8, -1.6), _who("cat", {"hat": ["party_hat", 2], "back": ["moth_wings", 5]}), _who("dragon"))


func _walnut_turn() -> void:
	var big := _new_walnut(SEA, 0.35)
	big.lamp = true
	await _fit(big, ["shell", "hearth", "jar", "whirl", "roomy", "echo", "bubbles"])
	_sit(big, 0, "fox")
	_sit(big, 1, "rabbit").dress(_who("rabbit", {"hat": ["straw_hat", 10]}))
	_sit(big, 2, "lion")
	_sit(big, 3, "cat")
	await _afloat(big, SEA + Vector3(0, -2.4, 0), 0.35, Basis(Vector3.UP, 0.35) * Vector3(0, 1.5, -5.0), -1.1)
	_look(big.global_transform * Vector3(-2.6, 1.8, -3.8), big.global_position + Vector3.UP * 0.6, 44.0)


func _walnut_turn2() -> void:
	await _walnut_turn()
	var big := _new_walnut(SEA, 0.35)
	_look(big.global_transform * Vector3(3.6, 1.6, 3.0), big.global_position + Vector3.UP * 0.6, 44.0)


## Every fitting there is on one hull, from two sides, to look for what bumps into what.
func _all(on: Ship, from: Vector3) -> void:
	on.lamp = true
	await _fit(on, SubFittings.ORDER)
	await _afloat(on, SEA + Vector3(0, -2.6, 0), 0.35)
	_sit(on, 0, "fox")
	for seat in range(int(on.spec.dry), on.crew.size()):
		_sit(on, seat, "rabbit")
	await wait(1.8)
	_look(on.global_transform * from, on.global_position + Vector3.UP * 0.35, 46.0)


func _all_nut() -> void:
	await _all(ship, Vector3(-2.7, 0.9, -2.2))


func _all_nut2() -> void:
	await _all(ship, Vector3(2.8, 0.7, 2.2))


func _all_walnut() -> void:
	await _all(_new_walnut(SEA, 0.35), Vector3(-3.4, 1.1, -2.8))


func _all_walnut2() -> void:
	await _all(_new_walnut(SEA, 0.35), Vector3(3.4, 1.0, 3.0))


func _seat_view(at: Vector3) -> void:
	_quiet(false)
	me().teleport(at + Vector3(0, 0.3, 1.5))
	world.shipyard.set_physics_process(true)
	await wait(0.4)
	world.shipyard.order(ship.id, "board")
	await until(func() -> bool: return ship.rider(me().id) == 0, 1.5)
	await wait(0.4)


func _seat() -> void:
	ship.lamp = true
	await _afloat(ship, SEA + Vector3(0, -7.0, 0), 0.35)
	await _seat_view(ship.global_position)
	await wait(0.6)


func _fit(on: Ship, ids: Array) -> void:
	for id: String in SubFittings.ORDER:
		on.put_fit(id, id in ids)
	on.jar = 0.7
	on.look_finished()
	await wait(0.6)


func _fitted() -> void:
	ship.lamp = true
	await _fit(ship, ["shell", "jar", "whirl", "echo", "moss", "bright"])
	await _afloat(ship, SEA + Vector3(0, -3.0, 0), 0.35, Basis(Vector3.UP, 0.35) * Vector3(0, 0, -2.0))
	await wait(1.8)
	_sit(ship, 0, "fox")
	_look(ship.global_transform * Vector3(-3.0, 1.0, -2.2), ship.global_position + Vector3.UP * 0.55, 46.0)


func _new_walnut(at: Vector3, yaw: float) -> Ship:
	for s: Ship in world.shipyard.ships.values():
		if s.kind == Ship.WALNUT:
			return s
	var made := world.shipyard._new_ship(world.shipyard._next_id, at, yaw)
	made.look_finished()
	return made


func _walnut() -> void:
	var big := _new_walnut(SEA, 0.35)
	big.lamp = true
	await _fit(big, ["shell", "hearth", "jar", "whirl", "roomy", "echo", "bubbles"])
	await _afloat(big, SEA + Vector3(0, -3.0, 0), 0.35, Basis(Vector3.UP, 0.35) * Vector3(0, 0, -2.0))
	await wait(1.8)
	_sit(big, 0, "fox")
	_look(big.global_transform * Vector3(3.2, 1.3, 2.6), big.global_position + Vector3.UP * 0.5, 48.0)


func _bench() -> void:
	world.shipyard.homes[branch.id] = ship
	Net.set_rule("free_building", true)
	# At the dock with a fitting in our paws.
	await _fit(ship, ["shell", "jar"])
	await _home(ship, branch)
	_quiet(false)
	me().teleport(branch.at() + ShipDock.turn(branch) * Vector3(0.5, 0.05, -1.7))
	Save.give({"fit_echo": 1})
	await wait(0.4)
	var to := ship.outfit.spot("echo", me().eye()) - me().eye()
	me().yaw = atan2(-to.x, -to.z)
	me().pitch = atan2(to.y, Vector2(to.x, to.z).length()) - 0.25
	await wait(0.4)
	print("PROMPT  ", me().hands.prompt)


func _window() -> void:
	Save.pack.erase("fit_echo")
	await _fit(ship, ["shell", "jar"])
	await _home(ship, branch)
	_quiet(false)
	me().teleport(branch.at() + ShipDock.turn(branch) * Vector3(0.9, 0.05, -1.7))
	await wait(0.3)
	main.hud.panels.open("dock", branch.id)
	await wait(0.4)


## The branch without a ship yet: one look says what E does.
func _build() -> void:
	Net.set_rule("free_building", false)
	Save.give(Ship.KINDS.hazelnut.cost)
	var yard := world.shipyard
	yard._empty_cradle(ship)
	yard.homes.erase(branch.id)
	yard._snap(ship, SEA, 0.0)
	_quiet(false)
	me().teleport(branch.at() + ShipDock.turn(branch) * Vector3(0.9, 0.05, -2.2))
	await wait(0.3)
	var to := ShipDock.control_at(branch) - me().eye()
	me().yaw = atan2(-to.x, -to.z)
	me().pitch = atan2(to.y, Vector2(to.x, to.z).length())
	await wait(0.4)
	print("PROMPT  ", me().hands.prompt)


func _workbench() -> void:
	Net.set_rule("free_building", false)
	Ideas.bought["hazelnut"] = true
	Ideas.bought["sub_fittings"] = true
	Save.give({"copper": 9, "glass": 6, "rope": 3, "fibre": 12, "plank": 20, "gear": 1})
	_quiet(false)
	main.hud.panels.open("workbench", 0)
	await wait(0.3)
	main.hud.panels._scroll.scroll_vertical = 100000
	await wait(0.3)


func _echo() -> void:
	Net.set_rule("free_building", true)
	await _fit(ship, ["shell", "jar", "echo"])
	var h := world.harvest
	var at := Vector3.ZERO
	for i in h.spots.size():
		if h.kinds[i] == "copper" and h.spots[i].y < -14.0 and h.spots[i].y > -34.0 and not world.caves.is_inside(h.spots[i] + Vector3.UP * 2.0):
			at = h.spots[i]
			break
	for i in 16:
		var a := TAU * i / 16.0
		var spot := at + Vector3(sin(a) * 9.0, 4.0, cos(a) * 9.0)
		if ship.fits(spot):
			at = spot
			break
	ship.lamp = true
	await _afloat(ship, at, 0.0)
	await _seat_view(at)
	world.shipyard.echo._listen_again()
	# Look at what answers first, a little under the middle of the picture.
	var to: Vector3 = world.shipyard.echo.answers[0][0] - me().eye()
	me().yaw = atan2(-to.x, -to.z)
	me().pitch = atan2(to.y, Vector2(to.x, to.z).length()) + 0.12
	await wait(2.2)
	print("PROMPT  ", me().hands.keys)


func _air() -> void:
	await _fit(ship, ["jar", "bubbles", "bright"])
	ship.lamp = true
	await _afloat(ship, SEA + Vector3(0, -5.0, 0), 0.35)
	var c := _sit(ship, 1, "rabbit")
	c.swimming = true
	c.global_position = ship.global_transform * Vector3(-1.9, -0.4, 0.8)
	await wait(1.6)
	_look(ship.global_transform * Vector3(-3.4, 0.7, -2.4), ship.global_position + Vector3(-0.2, 0.3, 0.2), 48.0)


func _items() -> void:
	_quiet(true)
	var n := 0
	var root := Node3D.new()
	world.add_child(root)
	root.global_position = Vector3(0, 60, 0)
	for id: String in SubFittings.ORDER:
		var m := MeshInstance3D.new()
		m.mesh = Items.mesh_of("fit_" + id)
		m.material_override = Scenery.material()
		m.position = Vector3((n % 5 - 2) * 1.25, (1 - n / 5) * 1.25, 0)
		m.rotation = Vector3(0.35, 0.6, 0)
		root.add_child(m)
		n += 1
	await wait(0.2)
	_look(Vector3(0, 60, 7.4), Vector3(0, 60, 0), 40.0)


## From the step behind, over the hood.
func _behind() -> void:
	ship.lamp = true
	await _fit(ship, ["shell", "jar", "bright"])
	await _afloat(ship, SEA + Vector3(0, -4.0, 0), 0.35)
	_sit(ship, 0, "fox")
	ship.crew[0] = 9
	await _seat_view(ship.global_position + Vector3(0.6, 0, 0.4))
	await until(func() -> bool: return ship.rider(me().id) == 1, 1.0)
	await wait(0.6)
	ship.crew[0] = 0


func _tools() -> void:
	ship.lamp = true
	await _fit(ship, ["arm", "drill", "bowl", "echo"])
	await _afloat(ship, SEA + Vector3(0, -4.0, 0), 0.35)
	_sit(ship, 0, "fox")
	await wait(0.4)
	_look(ship.global_transform * Vector3(-2.2, 0.5, -3.2), ship.global_position + Vector3(0, 0.1, 0), 42.0)
