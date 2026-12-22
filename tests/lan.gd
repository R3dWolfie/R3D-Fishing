extends Bot
## A world played alone, opened to the home network from the pause screen while it runs:
##   ... res://tests/lan.tscn -- --role=host --save=a.json
##   ... res://tests/lan.tscn -- --role=guest --save=b.json

const PORT := 24613
var port := PORT
var role := ""


func _ready() -> void:
	var override := OS.get_environment("R3D_COOP_TEST_PORT")
	if override.is_valid_int():
		port = int(override) + 14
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
	Net.play_solo()
	await wait(1.0)
	var body := me()
	check(Net.active and multiplayer.multiplayer_peer is OfflineMultiplayerPeer and body != null, "playing alone")
	Settings.now.pause = 1
	main.menu.open_pause()
	await wait(0.2)
	check(get_tree().paused and _button("Open to LAN") != null, "alone, the pause screen stops time and offers Open to LAN")
	var clock := Clock.now

	# Somebody else already has the port: say so and keep playing alone.
	var blocker := ENetMultiplayerPeer.new()
	blocker.create_server(port, 2)
	main.menu._open_to_lan(port)
	check(multiplayer.multiplayer_peer is OfflineMultiplayerPeer and Net.active and Net.settings.name == "", "a taken port leaves the world as it was")
	check(main.menu._root.visible and _text_with("Could not open port %d" % port), "and the pause screen says why")
	blocker.close()
	await wait(0.2)

	main.menu._open_to_lan(port)
	check(multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.get_unique_id() == 1 and Net.active, "open to the network, still the host")
	check(me() == body and world.players.size() == 1 and Clock.now >= clock, "the same world goes on: same player, the clock didn't start over")
	check(not get_tree().paused and main.menu._root.visible, "time goes on with the pause screen still up")
	check(_button("Open to LAN") == null and _text_with("1 of 4 here") and Net.settings.name == "Host's world", "the pause screen now shows who's here")
	check(Net.open_to_lan({"port": port + 1}) == "This world is already open", "opening twice is refused")
	main.menu.close()
	check(await until(func() -> bool: return world.players.size() == 2, 30.0), "a friend comes in")
	if world.players.size() == 2:
		var guest: Player = world.players.values().filter(func(p: Player) -> bool: return not p.local)[0]
		check(Net.name_of(guest.id) == "Guest", "the friend's name arrives: %s" % Net.name_of(guest.id))
	check(await until(func() -> bool: return world.players.size() == 1, 40.0), "and leaves again, the world stays open")
	check(Net.active and multiplayer.multiplayer_peer is ENetMultiplayerPeer, "still hosting")
	# As if a firewall dropped the game's UDP: on this number only the TCP port answers.
	Net.status.close()
	Net.status.open(port + 1, port)
	check(await until(func() -> bool: return world.players.size() == 2, 40.0), "a friend whose UDP doesn't get through comes in over TCP")
	check(await until(func() -> bool: return world.players.size() == 1, 40.0), "and leaves again")


func _guest() -> void:
	# Nobody there at all: it tries both ways and says so plainly.
	var heard := []
	Net.ended.connect(func(why: String) -> void: heard.append(why))
	Net.join("127.0.0.1:%d" % (port + 7))
	check(await until(func() -> bool: return not heard.is_empty(), 15.0) and heard[0] == "Nothing answers at that address", "an empty address says nothing answers: %s" % [heard])
	var inside := false
	for attempt in 6:
		var problem := Net.join("127.0.0.1:%d" % port)
		if attempt == 0:
			check(problem == "", "guest knocks")
		inside = await until(func() -> bool: return Net.active and world.players.size() == 2, 6.0)
		if inside:
			break
		Net.leave()
		await wait(1.0)
	check(inside, "guest is in the opened world, with the host")
	if not inside:
		return
	check(world.players.has(1) and Net.name_of(1) == "Host" and Net.rule("name") == "Host's world", "guest sees the host and the world's name")
	var seen := await until(func() -> bool: return world.shoal.views.size() > 60, 12.0)
	check(seen and world.shoal.fish.is_empty(), "guest sees %d fish and runs none" % world.shoal.views.size())
	await wait(1.0)
	Net.leave()
	await wait(2.0)
	var began := Time.get_ticks_msec()
	check(Net.join("127.0.0.1:%d" % (port + 1)) == "", "guest knocks where UDP goes nowhere")
	inside = await until(func() -> bool: return Net.active and world.players.size() == 2, 20.0)
	check(inside and Net._door is LanDoor, "and gets in over TCP by itself, after %.1f s" % ((Time.get_ticks_msec() - began) / 1000.0))
	seen = await until(func() -> bool: return world.shoal.views.size() > 60 and world.players.has(1), 12.0)
	check(seen and Net.name_of(1) == "Host", "playing through it: %d fish, the host is there" % world.shoal.views.size())
	Net.leave()
	await wait(0.5)


func _button(text: String) -> Button:
	for b: Node in main.menu.find_children("*", "Button", true, false):
		if (b as Button).text == text and b.is_visible_in_tree():
			return b
	return null


func _text_with(part: String) -> bool:
	for l: Node in main.menu.find_children("*", "Label", true, false):
		if (l as Label).text.contains(part) and l.is_visible_in_tree():
			return true
	return false
