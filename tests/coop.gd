extends Bot
## Two copies of the game talking to each other:
##   ... res://tests/coop.tscn -- --role=host --save=a.json
##   ... res://tests/coop.tscn -- --role=guest --save=b.json

const PORT := 24599
var port := PORT
const HOST_WATER := Vector3(40, -8, -89)
const GUEST_WATER := Vector3(44, -9, -113)
var role := ""


func _ready() -> void:
	var override := OS.get_environment("R3D_COOP_TEST_PORT")
	if override.is_valid_int():
		port = int(override)
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--role="):
			role = arg.trim_prefix("--role=")
	await start()
	Save.player_name = role.capitalize()
	Save.color = 1 if role == "host" else 2
	if role == "host":
		await _host()
	else:
		await _guest()
	finish()


func _host() -> void:
	check(Net.host({"port": port, "rules": {"scary": true}}) == "", "host opens the port")
	open_test_ideas()
	await wait(0.25)
	await _give_fish(0, "Kite")
	me().teleport(HOST_WATER)
	await tap("call")
	check(await until(func() -> bool: return me().companion != null and me().companion.global_position.distance_to(HOST_WATER) < 8.0, 6.0), "host's manta comes when called")
	check(await until(func() -> bool: return world.players.size() == 2, 20.0), "guest shows up")
	var guest: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
	check(Net.name_of(guest.id) == "Guest", "guest's name arrives: %s" % Net.name_of(guest.id))
	var heard: Array[String] = []
	world.shoal.someone_caught.connect(func(who: String, s: int, _w: float) -> void: heard.append("%s %s" % [who, FishDB.get_species(s).name]))
	check(await until(func() -> bool: return guest.line == Player.Line.OUT and guest.hook.y < -2.0, 20.0), "host sees the guest's line in the water")
	me().teleport(Scenery.SPAWN)
	check(await until(func() -> bool: return heard.size() > 0, 90.0), "host hears about the catch: %s" % [heard])
	var shown: Array = world.together.gestures.fish.get(guest.id, [])
	check(shown.size() == 5 and (shown[4] as Vector3).is_finite() and (shown[4] as Vector3).distance_to(guest.net_position) < 12.0, "and sees it fly from the water to the guest")
	check(await until(func() -> bool: return guest.swimming and guest.global_position.y < -8.0, 40.0), "host sees the guest dive")
	check(await until(func() -> bool: return world.beds._left.max() > 0.0, 60.0), "guest's bait is gone on the host too")
	var sting := world.sealife.beasts[Sealife.STING_START].sting
	check(await until(func() -> bool: return sting.fish_peer == guest.id and sting.fed, 12.0),
		"host sees the guest feed a stingray")
	var adopted := await until(func() -> bool: return guest.companion != null and guest.companion.data.name == "Puddle", 15.0)
	check(adopted and world.sealife.gone.has(13), "host sees the guest's named turtle and its wild route is empty")
	check(await until(func() -> bool: return guest.companion != null and guest.companion.global_position.distance_to(GUEST_WATER) < 8.0, 10.0), "host receives the turtle's position updates")
	world.lurker._calm = 0.0
	check(await until(func() -> bool: return world.lurker.mode == Lurker.Mode.CHARGE, 40.0), "it goes for the guest")
	check(await until(func() -> bool: return world.players.size() == 1, 60.0), "guest leaves cleanly")


func _guest() -> void:
	await wait(2.5)
	check(Net.join("127.0.0.1:%d" % port) == "", "guest connects")
	check(await until(func() -> bool: return Net.active and world.players.size() == 2, 15.0), "guest is in, with the host")
	if not Net.active:
		return
	await wait(1.0)
	var host: Player = world.players[1]
	var saw_host := await until(func() -> bool: return host.companion != null and host.companion.data.name == "Kite" and host.companion.global_position.distance_to(HOST_WATER) < 8.0, 9.0)
	check(saw_host and world.sealife.gone.has(0), "late guest sees the host's named manta at its current position and its old route is empty")
	check(world.shoal.views.size() > 60 and world.shoal.fish.is_empty(), "guest sees %d fish and runs none" % world.shoal.views.size())
	var before := {}
	for id: int in world.shoal.views:
		before[id] = world.shoal.views[id].position
	await wait(2.0)
	var moved := 0
	for id: int in before:
		if world.shoal.views.has(id) and world.shoal.views[id].position.distance_to(before[id]) > 0.2:
			moved += 1
	check(moved > 50, "they swim: %d moved" % moved)
	check(me().is_on_floor(), "guest stands on the pier")
	me().teleport(Vector3(0.6, Scenery.DECK + 0.1, -59))
	await wait(0.5)
	var caught := false
	for i in 3:
		await cast_to(0.9, 5.0)
		var r := await fish_once(60.0)
		print("guest fishing: ", r)
		if r == "caught":
			caught = true
			break
	# A Twain landed while it's in two counts as two.
	var twain := FishDB.ids().find("twain")
	var two := Save.bag.size() == 2 and Save.bag.all(func(f: Dictionary) -> bool: return int(f.species) == twain)
	check(caught and (Save.bag.size() == 1 or two), "guest catches a fish and keeps it")
	var spot := world.beds.nearest_to(Vector3(0, -15, -65))
	me().teleport(Vector3(3.5, -1.0, -62))
	me().oxygen = 40.0
	await swim_to(world.beds.spots[spot] + Vector3(0, 0.8, 0), 2.0)
	await wait(0.2)
	await tap("interact")
	check(await until(func() -> bool: return me().haul == 1, 3.0), "guest picks up bait")
	check(not world.beds._plants[spot].visible, "and the plant is gone")
	await _feed_sting()
	await _give_fish(13, "Puddle")
	me().teleport(GUEST_WATER)
	await tap("call")
	check(await until(func() -> bool: return me().companion != null and me().companion.global_position.distance_to(GUEST_WATER) < 6.0, 6.0), "guest's turtle comes when called")
	await wait(0.6)
	Save.tank_level = 2
	me().oxygen = 140.0
	me().teleport(world.lurker.net_head + Vector3(0, 6, 8))
	check(await until(func() -> bool: return me().frozen, 60.0), "guest gets bitten")
	check(await until(func() -> bool: return not me().frozen and me().is_on_floor(), 15.0), "and wakes up on the pier")
	Net.leave()
	await wait(0.5)
	check(world.players.is_empty() and world.shoal.views.is_empty() and not Net.active, "leaving clears the world")
	# Leaving and starting again has to work without a restart.
	Net.play_solo()
	await wait(1.0)
	check(me() != null and world.shoal.views.size() > 60 and me().is_on_floor(), "can start again right after")
	check(me().companion != null and me().companion.data.name == "Puddle" and world.sealife.gone.is_empty(), "guest's turtle moves to a solo world")


func _give_fish(id: int, title: String) -> void:
	world.lurker._calm = 999.0
	var beast := world.sealife.beasts[id]
	for i in 3:
		Save.bag.append({"species": 0, "weight": 0.25, "value": 1})
	me().teleport(beast.node.global_position - Vector3.UP * Player.EYE)
	await wait(0.3)
	var went := PackedStringArray()
	for i in 3:
		if me().companion != null:
			break
		if beast.node.global_position.distance_to(me().eye()) > 1.0:          # it swims on, and so do we
			me().teleport(beast.node.global_position - Vector3.UP * Player.EYE)
			await wait(0.1)
		await tap("bait")
		went.append("%.1f m, %d in the bag, %s" % [beast.node.global_position.distance_to(me().eye()), Save.bag.size(), "offered" if not Save.fish_on_offer.is_empty() else "nothing offered"])
		await until(func() -> bool: return Save.fish_on_offer.is_empty(), 1.5)
		await wait(0.26)
	if await until(func() -> bool: return me().companion != null, 3.0):
		Save.companion.name = title
		world.share_companion()
	check(me().companion != null and world.sealife.gone.has(id), "fed the wild animal and made it a companion (%s, %d gifts)" % [", ".join(went), Save.fish_gifts])


func _feed_sting() -> void:
	var animal := world.sealife.beasts[Sealife.STING_START]
	Save.bag.append({"species": 0, "weight": 0.24, "value": 5})
	var gift_count := Save.fish_gifts
	var stock := Save.bag.size()
	world.feed_wild(animal)
	await until(func() -> bool: return Save.fish_on_offer.is_empty(), 1.5)
	check(Save.bag.size() == stock and Save.fish_gifts == gift_count, "host returns a fish offered from far away")
	var at := world.sealife.pose(animal, Clock.now).origin
	me().teleport(at + Vector3(0.5, -0.42, 0))
	face(at + Vector3.UP * 0.1)
	await wait(0.36)
	await tap("bait")
	check(await until(func() -> bool: return animal.sting.fish_peer == me().id and Save.fish_gifts > gift_count, 3.0),
		"guest sees the fed stingray and uses one fish")
