extends "res://tests/base.gd"
## Does everything move evenly on the other one's screen? A friend who walks and swims, and the
## view of somebody aboard a boat or a submarine the friend steers. Two copies: tools/test.sh even

const PORT := 24731
var role := ""
var sync := ""
var watch := Callable()                # what to look at, each frame
var seen: Array = []
var _at := 0


func _process(_d: float) -> void:
	if watch.is_valid():
		seen.append([Time.get_ticks_usec(), watch.call()])


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="): role = arg.trim_prefix("--role=")
		if arg.begins_with("--sync="): sync = arg.trim_prefix("--sync=")
	process_priority = 2000
	Engine.max_fps = 120
	await start()
	b = world.base
	world.lurker.set_physics_process(false)
	Save.player_name = role.capitalize()
	if role == "host":
		check(Net.host({"port": coop_port(PORT)}) == "", "host opens the port")
		open_test_ideas()
		Net.set_rule("hunger", 0.0)
		Net.set_rule("thirst", 0.0)
	else:
		await wait(3.0)
		Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 30.0), "both are here")
	await wait(1.0)
	await _bodies()
	for kind: String in [Ship.ACORN, Ship.HAZELNUT]:
		await _aboard(kind)
	await meet("done")
	finish()


func meet(what: String) -> void:
	FileAccess.open(sync.path_join("%s_%s" % [what, role]), FileAccess.WRITE).store_string("x")
	await until(func() -> bool: return FileAccess.file_exists(sync.path_join("%s_%s" % [what, "guest" if role == "host" else "host"])), 40.0)


func friend() -> Player:
	return world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]


## How much the speed goes up and down from one 60th to the next, as a share of the speed itself.
func uneven(seconds: float, what: Callable) -> Array:
	seen = []
	watch = what
	await wait(seconds)
	watch = Callable()
	var steps: Array = []                  # at even times, so a hiccup of this computer doesn't count
	var t0: int = seen[0][0]
	var i := 0
	var t := 0.0
	while true:
		var us := t0 + int(t * 1000000.0)
		while i < seen.size() - 2 and seen[i + 1][0] < us:
			i += 1
		if i >= seen.size() - 2:
			break
		var share := clampf(inverse_lerp(float(seen[i][0]), float(seen[i + 1][0]), float(us)), 0.0, 1.0)
		steps.append((seen[i][1] as Vector3).lerp(seen[i + 1][1], share))
		t += 1.0 / 60.0
	var speed := 0.0
	for k in range(1, steps.size()):
		speed += steps[k].distance_to(steps[k - 1])
	speed /= maxf(1.0, steps.size() - 1.0)
	var off := 0.0
	for k in range(2, steps.size()):
		off += absf(steps[k].distance_to(steps[k - 1]) - steps[k - 1].distance_to(steps[k - 2]))
	return [off / maxf(1.0, steps.size() - 2.0) / maxf(speed, 0.0001), speed * 60.0]


## The better half: this computer has other things to do as well.
func calmest(seconds: float, what: Callable) -> Array:
	var a := await uneven(seconds * 0.5, what)
	var c := await uneven(seconds * 0.5, what)
	return a if a[0] < c[0] else c


func judge(what: String, got: Array, most: float) -> void:
	check(got[1] > 1.0 and got[0] < most, "%s: %d%% up and down from frame to frame at %.1f m/s" % [what, roundi(got[0] * 100.0), got[1]])


func _bodies() -> void:
	for part: Array in [["walks", Vector3(0, Scenery.DECK + 0.1, -32), 2.2], ["swims under water", Vector3(30, -6.0, -60), 2.2]]:
		await meet(part[0])
		if role == "guest":
			me().teleport(part[1])
			me().yaw = 0.0
			me().pitch = 0.0
			await wait(1.2)
			press("forward")
			await wait(0.5)
			var got := await uneven(part[2] - 0.2, func() -> Vector3: return me().camera.global_position)
			print("NOTE our own view, %s: %d%% at %.1f m/s, as even as it gets here" % [part[0], roundi(got[0] * 100.0), got[1]])
			await wait(0.6)
			press("forward", false)
		else:
			me().teleport(part[1] + Vector3(-6 if part[0] != "walks" else -1.5, 0.3, -5))
			await wait(1.8)
			var who := friend()
			judge("a friend who %s" % part[0], await calmest(part[2] - 0.2, func() -> Vector3: return who.global_position), 0.18)
		await meet(part[0] + "_end")


func _aboard(kind: String) -> void:
	await meet(kind)
	var yard := world.shipyard
	var ship: Ship
	if role == "host":
		ship = yard._new_ship(yard._next_id, Vector3(60, -0.3 if kind == Ship.ACORN else -8.0, -90), 0.0, kind)
		yard._next_id += 1
		ship.berth = Ship.Berth.FREE
		ship.jar = 1.0
		ship.look_finished()
		ship.crew[0] = friend().id
		ship.crew[1] = me().id
		for p: Player in world.players.values():
			yard.riders[p.id] = ship
		yard._new_helm(ship)
		yard._publish(ship)
	check(await until(func() -> bool: return yard.aboard(me().id) != null and yard.aboard(me().id).kind == kind, 8.0), "aboard the %s" % kind)
	ship = yard.aboard(me().id)
	if ship == null:
		return
	await meet(kind + "_go")
	if role == "guest":
		press("forward")
		await wait(2.6)
		var own := get_viewport().get_camera_3d()
		var got := await uneven(2.6, func() -> Vector3: return own.global_position)
		print("NOTE at the helm of the %s: %d%% at %.1f m/s, as even as it gets here" % [kind, roundi(got[0] * 100.0), got[1]])
		await wait(1.0)
		press("forward", false)
	else:
		await wait(2.6)                        # up to speed
		var cam := get_viewport().get_camera_3d()
		judge("our view in the %s a friend steers" % kind, await calmest(2.6, func() -> Vector3: return cam.global_position), 0.24)
	await meet(kind + "_end")
	if role == "host":
		yard._remove(ship) if yard.has_method("_remove") else ship.queue_free()
		yard.ships.erase(ship.id)
		yard.riders.clear()
	await wait(0.8)
