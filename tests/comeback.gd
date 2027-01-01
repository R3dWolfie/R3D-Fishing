extends Bot
## Leave and come back: the same place, the same hunger. Alone, then a host and a guest
## (use the co-op lock): tools/test.sh comeback [--solo]

const PORT := 24811
var role := "solo"
var sync := ""


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
		elif arg.begins_with("--sync="):
			sync = arg.trim_prefix("--sync=")
	await start()
	Save.player_name = {"host": "Hazel", "guest": "Moss"}.get(role, "Clover")
	match role:
		"host": await _host()
		"guest": await _guest()
		_: await _solo()
	finish()


const DOORWAY := Vector3(0, 1.36, -43.5)


func _mark(what: String) -> void:
	FileAccess.open(sync.path_join(what), FileAccess.WRITE).store_string("1")


func _marked(what: String) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(sync.path_join(what)), 30.0)


func _flat(p: Vector3, q: Vector3) -> float:
	return Vector2(p.x - q.x, p.z - q.z).length()


func _again() -> void:
	Net.leave()
	await wait(0.4)
	Net.play_solo()
	await wait(1.2)
	world.lurker.set_physics_process(false)


func _solo() -> void:
	Net.play_solo()
	await wait(0.8)
	world.lurker.set_physics_process(false)
	Net.set_rule("free_building", true)
	check(_flat(me().global_position, Scenery.SPAWN) < 3.0, "a new world begins on the pier (%s)" % me().global_position)
	# On the grass, hungry.
	var grass := Vector3(-9.0, world.terrain.height(-9.0, -14.0) + 0.1, -14.0)
	me().teleport(grass)
	me().yaw = 1.2
	Save.food = 23.0
	Save.drink = 31.0
	await wait(1.0)
	await _again()
	check(_flat(me().global_position, grass) < 0.6 and absf(me().global_position.y - grass.y) < 0.6, "back on the grass where we left (%s, was %s)" % [me().global_position, grass])
	check(absf(wrapf(me().yaw - 1.2, -PI, PI)) < 0.1, "looking the same way (%.2f)" % me().yaw)
	check(Save.food < 24.0 and Save.food > 20.0 and Save.drink < 32.0 and Save.drink > 27.0, "and as hungry and thirsty as before (%.0f, %.0f)" % [Save.food, Save.drink])
	# Down in the water: back at the surface above.
	me().teleport(Vector3(30, -9, -90))
	await wait(1.2)
	var dived := me().global_position
	check(world.base.is_wet(dived), "diving (%s)" % dived)
	await _again()
	check(_flat(me().global_position, dived) < 2.5 and me().global_position.y > -1.6 and me().oxygen > Save.tank_seconds() - 3.0, "back at the surface above, with full air (%s, %.0f s)" % [me().global_position, me().oxygen])
	# In a boat: the same seat.
	var yard := world.shipyard
	var boat: Ship = yard._new_ship(yard._next_id, Vector3(12, 0, -75), 0.4, Ship.ACORN)
	yard._next_id += 1
	yard._publish(boat)
	boat.crew[0] = me().id
	yard.riders[me().id] = boat
	yard._new_helm(boat)
	yard._publish(boat)
	await wait(1.2)
	check(me().boat() == boat, "in the boat")
	var id := boat.id
	await _again()
	check(me().boat() != null and me().boat().id == id and me().boat().rider(me().id) == 0, "back in our seat (%s)" % me().boat())
	yard.order(id, "detach")
	await wait(0.4)
	# Something was built there: home.
	me().teleport(grass)
	await wait(1.0)
	Net.leave()
	await wait(0.4)
	var path := World.world_path(Save.world_slot)
	var file := FileAccess.open(path, FileAccess.READ)
	var data: Dictionary = file.get_var()
	file.close()
	check(data.whereabouts.has("Clover"), "the world knows our name (%s)" % [data.whereabouts])
	data.pieces.append([9001, "chest", Vector3i.ZERO, 0, grass, 0.0, {"items": {}}])
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_var(data)
	file.close()
	Net.play_solo()
	await wait(1.4)
	check(_flat(me().global_position, Scenery.SPAWN) < 3.0, "with a chest standing there we're home instead (%s)" % me().global_position)
	# A game that closes takes its players out first and saves once more after that.
	me().teleport(grass + Vector3(3, 0, 0))
	await wait(1.0)
	var parent := me().get_parent()
	parent.remove_child(me())
	var kept: Array = world.whereabouts.save_state().get("Clover", [Vector3.ZERO])
	parent.add_child(world.me)
	check(_flat(kept[0], grass + Vector3(3, 0, 0)) < 0.6, "the last place stays while the game closes (%s)" % [kept])
	world.whereabouts.places["Clover"] = [Vector3.ZERO, 0.0, 0, -1]
	world.whereabouts.put_back(1)
	await wait(1.2)
	check(_flat(me().global_position, Scenery.SPAWN) < 3.0, "nobody wakes up inside the hill (%s)" % me().global_position)
	# Asleep: home as well, and an old world without any of this opens.
	me().teleport(grass + Vector3(3, 0, 0))
	await wait(0.8)
	me().asleep = true
	await wait(0.8)
	await _again()
	check(_flat(me().global_position, Scenery.SPAWN) < 3.0, "who leaves asleep wakes up at home (%s)" % me().global_position)
	world.whereabouts.load_state(null)
	world.whereabouts.load_state({"Moss": [Vector3.INF, 0.0, 0, -1], 3: [], "Hazel": [Vector3.ZERO, 0.0, 0, -1]})
	check(world.whereabouts.places.keys() == ["Hazel"], "nonsense in a world is left out")
	Net.leave()


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the port")
	world.lurker.set_physics_process(false)
	check(await until(func() -> bool: return world.players.size() == 2, 25.0), "guest joins")
	check(await _marked("there"), "guest went somewhere")
	check(await until(func() -> bool: return world.players.size() == 1, 10.0), "guest leaves")
	await wait(0.6)
	check(world.whereabouts.places.has("Moss"), "their place is kept (%s)" % [world.whereabouts.places])
	check(world.whereabouts.save_state().size() == 2, "and saved, beside ours")
	_mark("gone")
	check(await until(func() -> bool: return world.players.size() == 2, 25.0), "guest is back")
	check(await _marked("back"), "guest looked round")
	var them: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	check(_flat(them.net_position, Vector3(-9, 0, -14)) < 1.2, "we see them there too (%s)" % them.net_position)
	check(world.whereabouts.places.is_empty(), "nothing is kept twice")
	# Right into them: two in the same spot drift apart.
	me().teleport(them.net_position + Vector3(0.02, 0.05, 0.0))
	await wait(0.1)
	_mark("inside")
	await wait(2.0)
	var gap := _flat(me().global_position, them.net_position)
	check(gap > 0.55 and gap < 1.4, "nobody stays inside a friend's head (%.2f m)" % gap)
	me().sitting = true
	var sat := me().global_position
	await wait(0.6)
	check(_flat(me().global_position, sat) < 0.05, "who sits stays put")
	me().sitting = false
	# Both in one doorway, shoulder to shoulder: there's no room to the sides.
	world.base._add.rpc(900, "door", Vector3i(0, 0, -15), 1, Vector3.ZERO, 0.0, {"open": true}, false)
	await wait(0.5)
	me().teleport(DOORWAY - Vector3(0.1, 0, 0))
	_mark("doorway")
	check(await _marked("in_doorway"), "both stand in the doorway")
	await wait(2.5)
	gap = _flat(me().global_position, them.net_position)
	check(gap > 0.57 and gap < 1.6, "two in one doorway make room along it (%.2f m, us %s)" % [gap, me().global_position - DOORWAY])
	_mark("apart")
	Net.leave()


func _guest() -> void:
	await wait(3.0)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0), "guest is in")
	world.lurker.set_physics_process(false)
	await wait(1.0)
	var grass := Vector3(-9.0, world.terrain.height(-9.0, -14.0) + 0.1, -14.0)
	me().teleport(grass)
	Save.food = 40.0
	await wait(1.6)
	_mark("there")
	Net.leave_gracefully()
	check(await _marked("gone"), "host saw us go")
	await wait(0.5)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0), "in again")
	await wait(2.0)
	check(_flat(me().global_position, grass) < 0.8 and absf(me().global_position.y - grass.y) < 0.7, "a guest is back where they left (%s)" % me().global_position)
	check(Save.food < 41.0 and Save.food > 36.0, "still hungry (%.0f)" % Save.food)
	_mark("back")
	check(await _marked("doorway"), "a door stands on the pier")
	me().teleport(DOORWAY + Vector3(0.1, 0, 0))
	await wait(0.2)
	_mark("in_doorway")
	check(await _marked("apart"), "host stood next to us")
	await wait(0.5)
	Net.leave()
