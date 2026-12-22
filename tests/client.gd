extends Bot
## One player for tools/server_test.py. Says what happened; that script runs several.

var b: Base
var said: Array[String] = []
var ended := ""
var address := ""
var who := ""


func arg(name: String, other := "") -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--%s=" % name):
			return a.trim_prefix("--%s=" % name)
	return other


func _ready() -> void:
	who = arg("who")
	address = arg("address")
	await start()
	b = world.base
	Save.player_name = arg("name", who.capitalize())
	Save.pack = {"stone": 3}
	Chat.heard.connect(func(_id: int, from: String, text: String) -> void: said.append("%s: %s" % [from, text]))
	Net.ended.connect(func(reason: String) -> void: ended = reason)
	await call(who)
	finish()


func enter(secret := "fish") -> bool:
	ended = ""
	Net.join(address, secret)
	await until(func() -> bool: return Net.active or ended != "", 12.0)
	return Net.active


func heard(part: String, seconds := 6.0) -> bool:
	return await until(func() -> bool: return said.any(func(s: String) -> bool: return s.contains(part)), seconds)


func file_wait(name: String, seconds := 60.0) -> bool:
	return await until(func() -> bool: return FileAccess.file_exists(arg("meet").path_join(name)), seconds)


func file_mark(name: String) -> void:
	FileAccess.open(arg("meet").path_join(name), FileAccess.WRITE).close()


func anna() -> void:
	check(await enter(), "anna gets in with the password")
	if not Net.active:
		return
	await wait(1.0)
	check(Mods.active.size() == 2 and FishDB.ids().has("berry_bream") and Items.LIST.has("strawberry") and Pieces.LIST.has("picnic_table"), "the server's mods arrived by themselves")
	check(not Mods.active.any(func(m: Dictionary) -> bool: return m.has("path") or m.get("server_code", false)), "but none of their code did")
	check(Rules.much("growth") == 5.0, "and its rules")
	check(Save.guest and not Save.pack.has("stone"), "a separate pack on this server")
	check(world.me != null and me().is_on_floor(), "standing on the pier, with no host player around (%d here)" % world.players.size())
	check(await heard("Welcome to the test"), "welcome message")
	check(await until(func() -> bool: return Save.count("plank") == 12, 6.0), "the party mod gave a starter kit")
	b.build("floor", Vector3i(1, 0, -20), 0, Vector3.ZERO, 0.0)
	await wait(0.6)
	check(Save.count("plank") == 12 and not b.slots.has(Vector4i(1, 0, -20, 0)), "a server script can refuse a build, and you get it back")
	b.build("floor", Vector3i(1, 0, -14), 0, Vector3.ZERO, 0.0)
	me().teleport(Vector3(0, 1.5, -42))
	await wait(0.4)
	b.build("picnic_table", Vector3i.ZERO, 0, Vector3(3.0, 1.3, -42.0), 0.0)
	await wait(0.6)
	check(b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "picnic_table"), "built something from a mod")
	file_mark("built")
	await file_wait("ben_in")
	Chat.say("hello ben")
	Chat.say("/kick Ben")
	check(await heard("Only admins"), "can't kick without being admin")
	Chat.say("/login nope")
	Chat.say("/login boss")
	check(await heard("You're an admin now"), "admin with the admin password")
	Chat.say("/give Anna plank 5")
	check(await until(func() -> bool: return Save.count("plank") == 8, 5.0), "/give works (%d planks)" % Save.count("plank"))
	Chat.say("/top")
	check(await heard("Nobody caught") or await heard("Heaviest"), "commands from mods work")
	# Talk: a clean tone into the microphone path, standing next to Ben.
	me().teleport(Vector3(1.0, 1.4, -44))
	await file_wait("ben_ready")
	for i in 50:
		_talk_bit(0.04)
		await wait(0.04)
	file_mark("talked_near")
	await file_wait("ben_heard")
	me().teleport(Vector3(150, 1, 150))
	await wait(1.0)
	for i in 30:
		_talk_bit(0.04)
		await wait(0.04)
	file_mark("talked_far")
	Chat.say("/home")
	check(await until(func() -> bool: return me().global_position.distance_to(Scenery.SPAWN) < 3.0, 5.0), "/home moves you (from the mod)")
	# Something for Ben, with only the server between us.
	Save.give({"copper": 10})
	me().teleport(Vector3(-1.0, 1.4, -47.6))
	await wait(0.6)
	world.together.hand_over.offer(me(), "copper", 3)
	file_mark("copper_out")
	check(await until(func() -> bool: return Save.count("copper") == 7, 8.0), "handed Ben three copper")
	check(await until(func() -> bool: return Save.hand_over.values().all(func(book: Dictionary) -> bool: return book.out.is_empty()), 4.0), "and the server settled it")
	await file_wait("cleo_in")
	check(Net.roster.values().any(func(p: Dictionary) -> bool: return p.name == "Anna 2"), "two Annas get told apart")
	await file_wait("dora_done")
	Chat.say("/ban Ben")
	check(await until(func() -> bool: return Net.roster.size() == 2, 6.0), "banned Ben")
	await wait(2.5)
	Net.leave()
	await wait(0.5)
	check(not Save.guest and Save.count("stone") == 3 and not FishDB.ids().has("berry_bream"), "home again: own pack, no mods")
	check(await enter(), "and back in")
	await wait(1.0)
	check(Save.count("copper") == 7 and Save.count("plank") == 8, "the server kept the pack: %s" % Save.pack)
	file_mark("anna_done")


var _tone := 0.0


func _talk_bit(seconds: float) -> void:
	var raw := PackedVector2Array()
	for i in int(48000 * seconds):
		_tone += TAU * 300.0 / 48000.0
		var v := sin(_tone) * 0.4
		raw.append(Vector2(v, v))
	Voice.hear_mic(raw, 48000.0)


func ben() -> void:
	await file_wait("built")
	check(await enter(), "ben gets in")
	await wait(1.0)
	check(b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "picnic_table"), "sees what Anna built")
	file_mark("ben_in")
	check(await heard("Anna: hello ben", 10.0), "reads Anna's message")
	me().teleport(Vector3(-1.0, 1.4, -46))
	await wait(0.6)
	file_mark("ben_ready")
	await file_wait("talked_near")
	await wait(0.3)
	var anna_id := 0
	for id: int in Net.roster:
		if Net.name_of(id) == "Anna":
			anna_id = id
	var near: int = Voice._mouths.get(anna_id, {}).get("frames", 0)
	check(near > 35, "hears Anna nearby, %d of 50 sound frames" % near)
	file_mark("ben_heard")
	await file_wait("talked_far")
	await wait(0.3)
	var far: int = Voice._mouths.get(anna_id, {}).get("frames", 0)
	check(far - near < 3, "but not from 200 m away (%d more)" % (far - near))
	await file_wait("copper_out")
	await until(func() -> bool: return world.together.hand_over.offers.has(anna_id), 4.0)
	world.together.hand_over.take(anna_id)
	check(await until(func() -> bool: return Save.count("copper") == 3, 6.0), "takes three copper from Anna's paw")
	check(await until(func() -> bool: return ended != "", 90.0) and ended.contains("banned"), "gets told about the ban: %s" % ended)
	await wait(1.5)
	check(not await enter() and ended.contains("banned"), "and can't come back: %s" % ended)


func cleo() -> void:
	await file_wait("talked_far")
	check(await enter(), "a second Anna gets in")
	await wait(0.5)
	file_mark("cleo_in")
	await file_wait("anna_done", 120.0)
	await wait(1.0)


func dora() -> void:
	await file_wait("cleo_in")
	check(not await enter("") and ended.contains("password"), "no password: %s" % ended)
	check(not await enter("guess") and ended.contains("Wrong"), "wrong password: %s" % ended)
	check(not await enter() and ended.contains("full"), "right password, but no room: %s" % ended)
	file_mark("dora_done")


func later() -> void:
	# Through the menu, whose search for servers nearby ends after we're already in.
	var menu: Menu = main.menu
	menu._connect(address, "fish")
	check(await until(func() -> bool: return Net.active, 12.0), "in again after the server restarted")
	await wait(2.5)
	check(not menu._root.visible and not Controls.menu_open, "the menu stays away once you're in")
	var before := me()
	menu._try(address)
	check(Net.join(address, "fish") != "" and me() == before, "joining twice does nothing")
	await _shop()
	Net.leave()
	await wait(0.5)
	# The public server in your own house: typing its name has to find the way in.
	var here: Array = (await Net.status.look_around()).filter(func(s: Dictionary) -> bool: return Net.split_address(s.address)[1] == Net.split_address(address)[1])
	check(not here.is_empty(), "the server is found nearby")
	if not here.is_empty():
		Net.status.public_list = ""
		menu._public = [{"name": here[0].name, "address": "203.0.113.5"}]
		menu._lan = here
		check(menu._way_in("203.0.113.5:9894") == here[0].address and menu._way_in("203.0.113.6") == "203.0.113.6", "a public server at home is reached by its home address")
		menu._try("203.0.113.5")
		check(await until(func() -> bool: return menu._page == "password", 6.0), "and asks for the password like always")
		menu._connect(here[0].address, "fish")
		check(await until(func() -> bool: return Net.active, 12.0), "in by the home address")
		await wait(1.0)
	check(b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "picnic_table"), "the picnic table is still there")
	Chat.say("/top")
	check(await heard("Nobody caught") or await heard("Heaviest"), "mods still answer")


## Through a website instead of a port.
func webby() -> void:
	var card: Dictionary = await Net.status.look_at(address)
	check(card.get("name") == "Test Bay" and card.ping == -1, "the website tells about the server")
	check(not await enter("guess") and ended.contains("Wrong"), "a wrong password is wrong here too: %s" % ended)
	check(await enter(), "in through the website")
	await wait(1.0)
	check(b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "picnic_table"), "the whole world came along")
	Chat.say("/top")
	check(await heard("Nobody caught") or await heard("Heaviest"), "and the server hears us")
	Save.give({"wood": 4})
	await wait(2.5)
	Net.leave()
	await wait(0.5)
	check(Net._door == null and Net.get_children().filter(func(n: Node) -> bool: return n is WebDoor).is_empty(), "the door closes behind us")


func late_webby() -> void:
	check(await enter(), "somebody else can come the same way")
	await wait(0.5)
	address = "ws://127.0.0.1:9/play"
	Net.leave()
	await wait(0.3)
	check(not await enter() and ended.contains("reach"), "a door that isn't there: %s" % ended)


## A look at a server that's really out there: --who=visitor --address=...
func visitor() -> void:
	var began := Time.get_ticks_msec()
	check(await enter(""), "in, after %.1f s %s" % [(Time.get_ticks_msec() - began) / 1000.0, ended])
	if not Net.active:
		return
	Engine.max_fps = 60
	var heard_from := {}
	for i in int(arg("seconds", "12")) * 10:
		await wait(0.1)
		for id: int in world.players:
			if id != Net.my_id():
				heard_from[id] = maxi(heard_from.get(id, 0), world.players[id].last_heard)
	var peer := (multiplayer.multiplayer_peer as ENetMultiplayerPeer).get_peer(1)
	print("round trip %d ms, lost %.1f%%, %d pieces, day %d, with %s" % [peer.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME), peer.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / 655.36, b.pieces.size(), Clock.day(), Net.roster.values().map(func(p: Dictionary) -> String: return p.name)])
	check(Net.active and Save.guest, "still here at the end")
	Net.leave()
	await wait(1.0)


## Sell a fish and buy seeds with E and real clicks, on a pack the server lends us.
func _shop() -> void:
	Save.bag.append({"species": 1, "weight": 0.6, "value": 31})
	Save.touch()
	me().teleport(world.scenery.shop_spot + Vector3.UP * 0.4)
	await until(func() -> bool: return world.at_shop(me()) and me().hands.prompt.contains("Shop"), 5.0)
	await tap("interact")
	var panels: Panels = main.hud.panels
	check(await until(func() -> bool: return panels.kind == "shop", 2.0), "E opens the shop on a server")
	await _click(panels, "Sell 1 fish for $31")
	check(Save.bag.is_empty() and Save.money >= 31, "the shop takes the fish, $%d" % Save.money)
	var had: int = Save.money
	await _click(panels, "$%d" % Items.SEED_PRICES.values()[0])
	check(Save.money < had, "and sells seeds")
	panels.close()


func _click(panels: Panels, text: String) -> void:
	var found: Array = panels.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == text)
	if found.is_empty():
		check(false, "there is a button that says %s" % text)
		return
	await wait(0.1)
	var at: Vector2 = found[0].get_global_rect().get_center()
	for down: bool in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		event.position = at
		event.global_position = at
		get_window().push_input(event, true)
		await wait(0.07)
