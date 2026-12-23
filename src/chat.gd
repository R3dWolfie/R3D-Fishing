extends Node
## Text chat, and the commands people type into it. The host passes everything
## on, so it can also keep things tidy.

signal heard(id: int, who: String, text: String)      # id 0 is the game itself

const MOST := 200
const ADMIN := ["kick", "ban", "unban", "say", "rule", "time", "give", "tp", "save", "admin"]

var _pace := {}                  # host: peer -> when they last spoke


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func say(text: String) -> void:
	text = text.strip_edges().replace("\n", " ").left(MOST)
	if text.to_lower() == "/together" and Net.active and Net._world.me != null:
		Net._world.me.hands.wants_panel.emit("pair", 0)        # the two of you, on our own screen
		return
	if text and Net.active:
		_say.rpc_id(1, text)


## Host: the game has something to tell everyone.
func announce(text: String) -> void:
	if multiplayer.is_server() and Net.active:
		_hear.rpc(0, "", text.left(400))


func whisper(id: int, text: String) -> void:
	if id == 1 and Net.dedicated:
		print(text)
	elif multiplayer.is_server():
		_hear.rpc_id(id, 0, "", text.left(800))


@rpc("any_peer", "reliable", "call_local")
func _say(text: String) -> void:
	if not multiplayer.is_server():
		return
	var id := Net.sender()
	if not Net.roster.has(id):
		return
	text = text.strip_edges().replace("\n", " ").left(MOST)
	var now := Time.get_ticks_msec()
	var recent: Array = _pace.get(id, []).filter(func(t: int) -> bool: return now - t < 6000)
	if recent.size() >= 8:
		whisper(id, "Slow down a little")
		return
	_pace[id] = recent + [now]
	if text.begins_with("/"):
		command(id, text.trim_prefix("/"))
		return
	if not Net.settings.chat or text.is_empty() or Net.ask_mods("on_chat", [id, text]) == true:
		return
	if Net.dedicated:
		print("<%s> %s" % [Net.name_of(id), text])
	_hear.rpc(id, Net.name_of(id), text)


@rpc("authority", "reliable", "call_local")
func _hear(id: int, who: String, text: String) -> void:
	heard.emit(id, who, text)


## Runs on the host. id 1 is the host itself or the server's console.
func command(id: int, line: String) -> void:
	line = line.strip_edges()
	var words := line.split(" ", false)
	if words.is_empty():
		return
	var word := words[0].to_lower()
	var rest := words.slice(1)
	if word in ["give", "tp"]:
		rest = _player_args(line.substr(words[0].length()).strip_edges())
	if Net.ask_mods("on_command", [id, word, rest]) == true:
		return
	if word in ADMIN and not Net.is_admin(id):
		whisper(id, "Only admins can do that")
		return
	var world: World = Net._world
	match word:
		"login":
			var right := str(Net.settings.admin_password)
			if right and " ".join(rest) == right and Net.people.has(id):
				if not Array(Net.settings.admins).has(Net.people[id].token):
					Net.settings.admins.append(Net.people[id].token)
				whisper(id, "You're an admin now")
			else:
				await get_tree().create_timer(1.5).timeout
				whisper(id, "That's not it")
		"help":
			whisper(id, "/list  /me something  /together" + ("  /say  /kick name  /ban name  /unban name  /rule name value  /time 0-24  /give name item amount  /tp name name  /admin name  /save" if Net.is_admin(id) else ""))
		"list":
			var names: Array = Net.roster.keys().map(func(p: int) -> String: return Net.name_of(p))
			whisper(id, "%d of %d: %s" % [names.size(), Net.settings.max_players, ", ".join(names)])
		"me":
			_hear.rpc(0, "", "%s %s" % [Net.name_of(id), " ".join(rest)])
		"say":
			announce(" ".join(rest))
		"kick", "ban", "admin":
			var who := Net.find(" ".join(rest))
			if who == 0:
				whisper(id, "Nobody here by that name")
			elif word == "kick":
				announce("%s was kicked" % Net.name_of(who))
				Net.kick(who)
			elif word == "ban":
				announce("%s was banned" % Net.name_of(who))
				Net.ban(who)
			elif Net.people.has(who):
				Net.settings.admins.append(Net.people[who].token)
				whisper(who, "You're an admin now")
				whisper(id, "%s is an admin now" % Net.name_of(who))
		"unban":
			for key: String in Net.banned.keys():
				if Net.banned[key].to_lower() == " ".join(rest).to_lower():
					Net.banned.erase(key)
					whisper(id, "Welcome back, %s" % " ".join(rest))
		"rule":
			if rest.size() < 2 or not Rules.DEFAULTS.has(rest[0]):
				whisper(id, "Rules now: " + ", ".join(Rules.now.keys().map(func(k: String) -> String: return "%s %s" % [k, Rules.now[k]])))
				return
			Net.set_rule(rest[0], rest[1] in ["true", "on", "yes", "1"] if Rules.DEFAULTS[rest[0]] is bool else rest[1].to_float())
			announce("%s is now %s" % [rest[0], Rules.now[rest[0]]])
		"time":
			if rest.is_empty():
				whisper(id, "Day %d, %d o'clock" % [Clock.day(), int(Clock.part() * 24.0 + 6.0) % 24])
			else:
				world.clock.jump(fposmod(rest[0].to_float() - 6.0, 24.0) / 24.0)
		"give":
			var who := Net.find(rest[0]) if rest.size() in [2, 3] else 0
			if who == 0 or not (Items.LIST.has(rest[1]) or Items.TOOLS.has(rest[1]) or rest[1] == "glow_bait"):
				whisper(id, '/give name item amount, like /give "Red Fish" plank 20')
			else:
				world.base._give.rpc_id(who, {rest[1]: clampi(rest[2].to_int() if rest.size() > 2 else 1, 1, 999)})
		"tp":
			var who := Net.find(rest[0]) if rest.size() == 2 else 0
			var to := Net.find(rest[1]) if rest.size() == 2 else 0
			if not world.players.has(who) or not world.players.has(to):
				whisper(id, '/tp name name, like /tp Red "Alice 2"')
			else:
				world.send_to(who, world.players[to].global_position + Vector3(0, 0.3, 0))
		"save":
			world.save_world()
			whisper(id, "Saved")
		_:
			whisper(id, "No such command. Try /help")


static func _player_args(text: String) -> PackedStringArray:
	# An argument is one word or a double-quoted name. Quotes may be escaped.
	var pattern := RegEx.create_from_string(r'(?:^|\s+)(?:"((?:[^"\\]|\\["\\])*)"|([^\s"]+))(?=\s|$)')
	var args := PackedStringArray()
	var end := 0
	for token: RegExMatch in pattern.search_all(text):
		if token.get_start() != end:
			return []
		end = token.get_end()
		args.append(token.get_string(1).c_unescape() if token.get_start(1) >= 0 else token.get_string(2))
	return args if end == text.length() else PackedStringArray()
