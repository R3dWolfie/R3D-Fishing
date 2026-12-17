extends Bot
## Building together, two copies of the game. Run with tools/coop_test.sh.

const PORT := 24598
var role := ""
var b: Base


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	b = world.base
	Save.player_name = role.capitalize()
	if role == "host":
		await _host()
	else:
		await _guest()
	finish()


func kinds(kind: String) -> Array:
	return b.pieces.values().filter(func(p: Base.Piece) -> bool: return p.kind == kind)


func _host() -> void:
	check(Net.host({"port": coop_port(PORT)}) == "", "host opens the port")
	open_test_ideas()
	world.lurker.set_physics_process(false)
	Save.pack = {"plank": 60, "wood": 20, "stone": 40}
	# Something to find when the guest arrives late.
	b.build("floor", Vector3i(1, 0, -14), 0, Vector3.ZERO, 0.0)
	b.build("floor", Vector3i(2, 0, -14), 0, Vector3.ZERO, 0.0)
	me().teleport(Vector3(1, 1.4, -42))
	b.build("chest", Vector3i.ZERO, 0, Vector3(3.5, 1.3, -42.0), 0.0)
	await wait(0.2)
	var chest: Base.Piece = kinds("chest")[0]
	b.ask(chest.id, "put", {"paid": {"plank": 30, "rope": 2}})
	for i in world.harvest.spots.size():
		if world.harvest.kinds[i] == "pebble" and i % 3 == 0:
			world.harvest.away[i] = 500.0
			world.harvest._set_there.rpc(i, false)
	Clock.now = Clock.DAY * 0.3
	check(await until(func() -> bool: return world.players.size() == 2, 25.0), "guest joins")
	check(await until(func() -> bool: return kinds("wall").size() == 1, 20.0), "host sees the guest's wall")
	check(chest.data.items.get("plank", 0) == 27, "paid for from the shared chest: %s" % chest.data.items)
	check(await until(func() -> bool: return kinds("door").size() == 1 and kinds("door")[0].data.get("open", false), 20.0), "host sees the guest open a door")
	check(await until(func() -> bool: return kinds("bed").size() == 2, 20.0), "two beds")
	Clock.now = Clock.DAY * 0.8
	world.clock._set_now.rpc(Clock.now)
	await wait(1.5)
	var mine: Base.Piece = kinds("bed").filter(func(p: Base.Piece) -> bool: return p.data.get("who", "") != "Guest")[0]
	me().asleep = true
	me().bed_id = mine.id
	b.ask(mine.id, "sleep", {"nap": true})
	await wait(0.5)
	check(Clock.is_night(), "one asleep isn't enough")
	check(await until(func() -> bool: return not Clock.is_night(), 20.0) and not me().asleep, "morning once both sleep, day %d" % Clock.day())
	var guest: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	check(await until(func() -> bool: return guest.held == "hammer", 10.0), "host sees the guest's hammer")
	check(await until(func() -> bool: return world.players.size() == 1, 30.0), "guest leaves")
	check(b.pieces.size() >= 7, "what they built stays: %d pieces" % b.pieces.size())


func _guest() -> void:
	await wait(3.0)
	Net.join("127.0.0.1:%d" % coop_port(PORT))
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 15.0), "guest is in")
	if not Net.active:
		return
	await wait(1.0)
	check(kinds("floor").size() == 2 and kinds("chest").size() == 1, "sees what was built before")
	check(b.strength.size() == b.slots.size(), "and knows what holds it up")
	var gone := 0
	for i in world.harvest.spots.size():
		gone += int(not world.harvest.is_there(i))
	check(gone > 10, "sees which stones are already picked: %d" % gone)
	check(absf(Clock.part() - 0.3) < 0.05, "same time of day (%.2f)" % Clock.part())
	me().teleport(Vector3(1, 1.4, -42))
	await wait(0.5)
	Save.pack = {}
	Save.tools = ["rod", "hammer"]
	var why := b.build("wall", Vector3i(2, 0, -14), 0, Vector3.ZERO, 0.0)
	check(why == "", "empty pack, builds from the chest %s" % why)
	await wait(0.5)
	why = b.build("wall", Vector3i(2, 0, -14), 0, Vector3.ZERO, 0.0)
	check(why != "", "same wall twice: %s" % why)
	b._request_build.rpc_id(1, "floor", Vector3i(1, 0, -14), 0, Vector3.ZERO, 0.0, {"plank": 3}, {})
	await wait(0.5)
	check(Save.count("plank") == 3, "a refused request gives the planks back")
	Save.pack = {"plank": 40, "fibre": 20}
	b.build("door", Vector3i(2, 0, -14), 1, Vector3.ZERO, 0.0)
	await wait(0.5)
	b.ask(kinds("door")[0].id, "toggle")
	await wait(1.0)
	b.build("bed", Vector3i.ZERO, 0, Vector3(5.5, 1.3, -42.0), 0.0)
	b.build("floor", Vector3i(-1, 0, -14), 0, Vector3.ZERO, 0.0)
	await wait(0.5)
	b.build("bed", Vector3i.ZERO, 0, Vector3(-3.0, 1.3, -42.0), 0.0)
	await wait(0.5)
	check(kinds("bed").size() == 2, "built two beds")
	b.ask(kinds("bed")[0].id, "sleep")
	check(await until(func() -> bool: return Clock.is_night(), 15.0), "night falls for the guest too")
	await wait(3.0)
	me().asleep = true
	me().bed_id = kinds("bed")[0].id
	b.ask(me().bed_id, "sleep", {"nap": true})
	check(await until(func() -> bool: return not Clock.is_night() and not me().asleep, 10.0), "wakes up in the morning")
	me().hold("hammer")
	await wait(1.5)
	Net.leave()
	await wait(0.3)
	check(b.pieces.is_empty(), "guest's copy is cleared")
