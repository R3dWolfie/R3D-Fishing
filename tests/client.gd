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
	Save.give({"copper": 7})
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
	check(await enter(), "in again after the server restarted")
	await wait(1.0)
	check(b.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == "picnic_table"), "the picnic table is still there")
	Chat.say("/top")
	check(await heard("Nobody caught") or await heard("Heaviest"), "mods still answer")
