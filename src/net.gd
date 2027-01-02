extends Node
## Starting, joining and leaving a session, and who is in it.
## The host runs the world; players move themselves. A host can be one of the
## players or a server with nobody sitting at it (see server.gd).

signal started
signal ended(reason: String)
signal roster_changed
signal joined(id: int, who: String)
signal left(id: int, who: String)

const PORT := 9894
const VERSION := 21
const SITE := "fishing.r3dwolfie.com"      # its public server is joined through the website
const MOST_PLAYERS := 250
const HELLO_SECONDS := 10.0
const PROFILE_WAIT_MS := 3000
## How long a direct join waits for an answer before trying the host's TCP port instead.
const QUICK_KNOCK_MS := 3000

## How the host runs things. Servers read all of this from their own file.
const SETTINGS := {
	"name": "", "message": "", "port": PORT, "max_players": 4, "password": "",
	"keep_packs": "player",      # "server": everyone has a separate pack here
	"chat": true, "voice": true, "voice_distance": 32.0,
	"mods": [], "rules": {}, "admins": [], "admin_password": "",
}

var active := false
var dedicated := false
var roster := {}                 # peer id -> {name, color, look}
var settings := SETTINGS.duplicate(true)
var scripts: Array = []          # running server.gd mods
var client_scripts: Array = []
var people := {}                 # host: peer -> {token, address}
var banned := {}                 # host: token or address -> name
var status := ServerStatus.new()
var profile_folder := ""         # host: where packs are kept, if the server keeps them
var password := ""               # what we'll say when joining
var remote_settings := {}        # what the host told us
var _world: World
var _door: Node                  # WebDoor or LanDoor, when we came in through one
var _lan_way := []               # [host, port] while a direct join may still go over TCP
var _replies := 0                # packets that came back on the direct way, to say why it failed
var _waiting := {}               # host: peer -> seconds since they connected
var _profile_left := 0.0
var _profile_due := false
var _profile_serial := 0
var _profile_waiting := 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(status)
	multiplayer.peer_connected.connect(_on_peer)
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_failed)
	multiplayer.server_disconnected.connect(func() -> void: leave("The server closed"))


## Are we the host? Also answers when the host has just hung up, where the engine complains.
func we_host() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and peer.get_connection_status() != MultiplayerPeer.CONNECTION_DISCONNECTED and multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id()


func sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else my_id()


func name_of(id: int) -> String:
	return roster.get(id, {}).get("name", "Someone")


func rule(key: String) -> Variant:
	return settings.get(key) if multiplayer.is_server() else remote_settings.get(key, SETTINGS.get(key))


# Hosting

func play_solo() -> void:
	_cancel_door()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	settings = SETTINGS.duplicate(true)
	settings.mods = Save.mods_on.duplicate()
	settings.rules = Save.world_rules[Save.world_slot - 1].duplicate()
	_begin_as_host()


## `with` is any part of SETTINGS. Returns what went wrong, or "".
func host(with: Dictionary = {}) -> String:
	_cancel_door()
	settings = SETTINGS.duplicate(true)
	settings.name = "%s's world" % Save.player_name
	settings.mods = Save.mods_on.duplicate()
	if not dedicated:
		settings.rules = Save.world_rules[Save.world_slot - 1].duplicate()
	settings.merge(with, true)
	var problem := _open_door()
	if problem:
		return problem
	_begin_as_host()
	return ""


## A world played alone opens to others while it runs, and goes on as it was: same
## world, same time of day. `with` is any part of SETTINGS. Returns what went wrong, or "".
func open_to_lan(with: Dictionary = {}) -> String:
	if not active or not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		return "This world is already open"
	var alone := settings
	settings = SETTINGS.duplicate(true)
	settings.name = "%s's world" % Save.player_name
	settings.mods = alone.mods
	settings.rules = alone.rules
	settings.merge(with, true)
	var problem := _open_door()
	if problem:
		settings = alone
		return problem
	# Our id stays 1, so everything we own stays ours, and nothing is sent until someone comes.
	roster_changed.emit()
	return ""


## Takes the game's port for others to come in, with what settings says.
func _open_door() -> String:
	settings.max_players = clampi(int(settings.max_players), 1, MOST_PLAYERS)
	var peer := ENetMultiplayerPeer.new()
	# One more than we want, so a full server can say so instead of going quiet.
	if peer.create_server(int(settings.port), settings.max_players + 1) != OK:
		return "Could not open port %d. Is another server using it?" % settings.port
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	multiplayer.multiplayer_peer = peer
	status.open(int(settings.port))
	return ""


func _begin_as_host() -> void:
	Rules.apply(settings.rules if settings.rules is Dictionary else {})
	var mods := Mods.chosen(settings.mods if settings.mods is Array else [])
	for mod: Dictionary in mods:
		var r: Dictionary = Rules.now.duplicate()
		r.merge(mod.rules, true)
		Rules.apply(r)
	if settings.rules is Dictionary and not settings.rules.is_empty():
		var r: Dictionary = Rules.now.duplicate()
		r.merge(settings.rules, true)      # the server's own word is final
		Rules.apply(r)
	Mods.use(mods)
	roster = {} if dedicated else {1: {"name": Save.player_name, "color": Save.color, "look": Save.look()}}
	people.clear()
	_waiting.clear()
	active = true
	started.emit()
	roster_changed.emit()
	scripts = Mods.start_code("server", self, _world)
	if not dedicated:
		client_scripts = Mods.start_code("client", self, _world)
	ask_mods("on_start")


func set_world(world: World) -> void:
	_world = world


# Joining

func join(address: String, with_password := "") -> String:
	if active or _door != null:
		return "Leave this world first"
	password = with_password
	var web := web_way(address)
	if web.is_empty():
		var parts := split_address(address)
		_lan_way = parts
		_replies = 0
		return _knock(parts[0], parts[1], true)
	_door = WebDoor.new()
	add_child(_door)
	_go_through(_door, web)
	return ""


func _go_through(door: Node, where: Variant) -> void:
	var port: int = await door.open(where)
	if door != _door:
		return
	if port == 0 or _knock("127.0.0.1", port) != "":
		leave(_why_not() if door is LanDoor else "Could not reach that server")


## Nobody answered the direct way. Before giving up, try the host's TCP port, which gets
## through firewalls that drop the game's UDP. Nothing for anyone to set up.
func _on_failed() -> void:
	if _lan_way.is_empty() or _door != null:
		leave(_why_not())
		return
	print("Join: no answer the direct way (%d packets came back), trying the TCP way" % _replies)
	var way := _lan_way
	_lan_way = []
	_door = LanDoor.new()
	add_child(_door)
	_go_through(_door, way)


## Why a join didn't work, as plainly as we can tell, with the details in the log.
func _why_not() -> String:
	var door := _door as LanDoor
	var tcp := door.result if door != null else ""
	print("Join failed: %d packets came back the direct way, the TCP way: %s" % [_replies, tcp if tcp else "not tried"])
	if tcp == "old":
		return "That world runs an older game. Update both and try again"
	if _replies > 0:
		return "The world answers, but the game couldn't connect"
	if tcp == "closed":
		return "Nothing answers at that address"
	return "Could not reach that server"


func _cancel_door() -> void:
	if _door != null:
		_door.queue_free()
		_door = null


func _knock(host: String, port: int, quick := false) -> String:
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(host, port) != OK:
		return "That address doesn't work"
	peer.host.compress(ENetConnection.COMPRESS_RANGE_CODER)
	if quick:
		for line: ENetPacketPeer in peer.host.get_peers():
			line.set_timeout(32, QUICK_KNOCK_MS, QUICK_KNOCK_MS)
	multiplayer.multiplayer_peer = peer
	return ""


## The web socket behind an address, or "" for an ordinary one.
static func web_way(address: String) -> String:
	if WebDoor.is_web(address):
		return address
	return "wss://%s/play" % SITE if split_address(address)[0].to_lower().trim_suffix(".") == SITE else ""


static func same_place(a: String, b: String) -> bool:
	var web := web_way(a)
	return web == web_way(b) if web else web_way(b).is_empty() and split_address(a) == split_address(b)


## How an address looks to people.
static func plain(address: String) -> String:
	return address.trim_prefix("wss://").trim_prefix("ws://").trim_suffix("/play")


static func split_address(address: String) -> Array:
	var ip := address.strip_edges()
	var port := PORT
	if ip.begins_with("[") and ip.contains("]"):
		var end := ip.find("]")
		if ip.substr(end + 1).begins_with(":"):
			port = clampi(ip.substr(end + 2).to_int(), 1, 65535)
		ip = ip.substr(1, end - 1)
	elif ip.count(":") == 1:
		port = clampi(ip.get_slice(":", 1).to_int(), 1, 65535)
		ip = ip.get_slice(":", 0)
	return [ip if ip else "127.0.0.1", port]


static func valid_join_address(address: String) -> bool:
	if address.is_empty() or address.length() > 260:
		return false
	if WebDoor.is_web(address):
		return RegEx.create_from_string("\\Awss?://[A-Za-z0-9](?:[A-Za-z0-9.-]{0,250}[A-Za-z0-9])?(?::[0-9]{1,5})?/[A-Za-z0-9._~/-]*\\z").search(address) != null
	var host := address
	var port := ""
	var has_port := false
	if address.begins_with("["):
		var end := address.find("]")
		if end < 0:
			return false
		host = address.substr(1, end - 1)
		if not host.contains(":") or not host.is_valid_ip_address():
			return false
		var suffix := address.substr(end + 1)
		if not suffix.is_empty() and not suffix.begins_with(":"):
			return false
		has_port = not suffix.is_empty()
		port = suffix.substr(1)
	elif address.count(":") > 1:
		return host.is_valid_ip_address()
	else:
		host = address.get_slice(":", 0)
		has_port = address.contains(":")
		port = address.get_slice(":", 1)
		var label := RegEx.create_from_string("\\A[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\\z")
		if host.length() > 253:
			return false
		if host.contains(".") and host.lstrip("0123456789.").is_empty() and not host.is_valid_ip_address():
			return false
		for part: String in host.trim_suffix(".").split("."):
			if label.search(part) == null:
				return false
	return not has_port or (port.length() <= 5 and port.is_valid_int() and port.lstrip("0123456789").is_empty()
		and int(port) > 0 and int(port) <= 65535)


func leave(reason := "", send_profile := true) -> void:
	var was := active
	if active:
		if send_profile and _can_send_profile():
			_profile.rpc_id(1, Save.profile())
			for i in 3:
				multiplayer.poll()
		ask_mods("on_stop")
	_profile_due = false
	_profile_waiting = 0
	for s: Node in scripts + client_scripts:
		s.queue_free()
	scripts = []
	client_scripts = []
	status.close()
	active = false
	roster.clear()
	ended.emit(reason)
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_cancel_door()
	_lan_way = []
	Save.come_home()
	if was:
		Rules.reset()
		Mods.use([])
	remote_settings = {}


func leave_gracefully() -> void:
	if not _can_send_profile():
		leave()
		return
	var peer := multiplayer.multiplayer_peer
	_profile_serial += 1
	var receipt := _profile_serial
	_profile_waiting = receipt
	var deadline := Time.get_ticks_msec() + PROFILE_WAIT_MS
	if rpc_id(1, &"_profile", Save.profile(), receipt) == OK:
		while _profile_waiting == receipt and Time.get_ticks_msec() < deadline and _can_send_profile():
			await get_tree().process_frame
	if peer == multiplayer.multiplayer_peer:
		leave("", false)


func _on_connected() -> void:
	if _door is LanDoor:
		print("Join: in over the TCP way; %d packets had come back the direct way" % _replies)
	_lan_way = []
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer != null:
		for line: ENetPacketPeer in peer.host.get_peers():
			line.set_timeout(32, 5000, 30000)       # ENet's own, now that we're in
	_hello.rpc_id(1, {"version": VERSION, "power": true, "walnut": true, "name": Save.player_name, "color": Save.color, "look": Save.look(), "token": Save.token, "password": password.sha256_text()})


# The host's door

func _on_peer(id: int) -> void:
	var line := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if line != null and (multiplayer.is_server() or id == 1):
		# When answers come unevenly, as they do while a world loads, ENet throws away
		# voice and movement before sending it. We send little, so it all may go out.
		line.get_peer(id).throttle_configure(5000, ENetPacketPeer.PACKET_THROTTLE_SCALE, 0)
	if multiplayer.is_server():
		_waiting[id] = 0.0


func _process(delta: float) -> void:
	if not active and _door == null and not _lan_way.is_empty():
		var knocking := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if knocking != null and knocking.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTING:
			_replies += int(knocking.host.pop_statistic(ENetConnection.HOST_TOTAL_RECEIVED_PACKETS))
	if not active:
		return
	if multiplayer.is_server():
		for id: int in _waiting.keys():
			_waiting[id] += delta
			if _waiting[id] > HELLO_SECONDS:
				_waiting.erase(id)
				_drop(id)
		ask_mods("on_tick", [delta])
	if _profile_due and _profile_waiting == 0:
		_profile_left -= delta
		if _profile_left <= 0.0:
			_profile_due = false
			_profile.rpc_id(1, Save.profile())


func _address(id: int) -> String:
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	var conn := peer.get_peer(id) if peer != null else null
	if conn == null:
		return ""
	var came := status.door_address(conn.get_remote_port()) if conn.get_remote_address() == "127.0.0.1" else ""
	return came if came else conn.get_remote_address()


func _drop(id: int) -> void:
	if multiplayer.multiplayer_peer is ENetMultiplayerPeer and multiplayer.get_peers().has(id):
		multiplayer.multiplayer_peer.disconnect_peer(id)


func _turn_away(id: int, why: String) -> void:
	_refuse.rpc_id(id, why)
	_waiting.erase(id)
	get_tree().create_timer(0.6).timeout.connect(_drop.bind(id))


@rpc("any_peer", "reliable")
func _hello(card: Dictionary) -> void:
	if not multiplayer.is_server() or not active:
		return
	var id := sender()
	if roster.has(id):
		return
	if card.get("version", 0) != VERSION:
		_turn_away(id, "The server has a different version of the game")
		return
	var token := str(card.get("token", "")).left(64).sha256_text()
	var address := _address(id)
	if banned.has(token) or banned.has(address):
		_turn_away(id, "You're banned from this server")
		return
	if settings.password and card.get("password", "") != str(settings.password).sha256_text():
		_turn_away(id, "Wrong password" if password_given(card) else "This server has a password")
		return
	if roster.size() >= settings.max_players:
		_turn_away(id, "The server is full, %d of %d" % [roster.size(), settings.max_players])
		return
	for other: int in people:
		if people[other].token == token:
			_turn_away(id, "You're already on this server")
			return
	var who := str(card.get("name", "")).strip_edges().replace("\n", " ").left(16)
	if who.is_empty():
		who = "Angler"
	var taken := roster.values().map(func(p: Dictionary) -> String: return p.name)
	var plain := who
	var n := 2
	while taken.has(who):
		who = "%s %d" % [plain.left(13), n]
		n += 1
	_waiting.erase(id)
	people[id] = {"token": token, "address": address, "power": card.get("power", false) == true}
	var kept: Variant = _read_profile(token) if settings.keep_packs == "server" else null
	_welcome.rpc_id(id, {"rules": Rules.now, "mods": Mods.for_guests(), "profile": kept, "keep": settings.keep_packs == "server",
		"settings": {"power": true, "walnut": true, "name": settings.name, "message": settings.message, "max_players": settings.max_players, "chat": settings.chat, "voice": settings.voice, "voice_distance": settings.voice_distance}})
	var look := _tidy_look(card.get("look", {}))
	var fur := int(look.character.fur) if look.has("character") else posmod(int(card.get("color", 0)), 6)
	roster[id] = {"name": who, "color": fur, "look": look, "walnut": card.get("walnut") == true}
	_set_roster.rpc(roster)
	joined.emit(id, who)
	ask_mods("on_join", [id, who])


func password_given(card: Dictionary) -> bool:
	return card.get("password", "") != "".sha256_text()


func _on_peer_left(id: int) -> void:
	_waiting.erase(id)
	people.erase(id)
	if active and multiplayer.is_server() and roster.has(id):
		var who := name_of(id)
		roster.erase(id)
		_set_roster.rpc(roster)
		left.emit(id, who)
		ask_mods("on_leave", [id, who])


@rpc("authority", "reliable")
func _refuse(reason: String) -> void:
	leave.call_deferred(reason)


@rpc("authority", "reliable")
func _welcome(what: Dictionary) -> void:
	remote_settings = what.get("settings", {})
	Rules.apply(what.get("rules", {}))
	Mods.use(Mods.from_host(what.get("mods", [])))
	if what.get("keep", false):
		Save.lend(what.profile if what.get("profile") is Dictionary else {})


@rpc("authority", "reliable", "call_local")
func _set_roster(value: Dictionary) -> void:
	if not multiplayer.is_server() and not active and not value.has(my_id()):
		return                  # someone else's news, we're still at the door
	roster = value
	if not active:
		active = true
		started.emit()
		if Save.guest:
			show_look.call_deferred()
	roster_changed.emit()


# How we and our rod look

func show_look() -> void:
	if active:
		_look.rpc_id(1, Save.look())


static func tidy_rod_style(look: Dictionary) -> Dictionary:
	var clean := {"charms": [], "paint": ["", ""]}
	var charms: Variant = look.get("charms")
	if charms is Array:
		for id: Variant in charms.slice(0, 3):
			if id is String and Items.LIST.get(id, {}).has("charm"):
				clean.charms.append(id)
	var paint: Variant = look.get("paint")
	if paint is Array:
		for i in mini(2, paint.size()):
			if paint[i] is String and paint[i] in Items.FLOWERS:
				clean.paint[i] = paint[i]
	return clean


static func _tidy_look(look: Variant) -> Dictionary:
	var raw: Dictionary = look if look is Dictionary else {}
	var clean := tidy_rod_style(raw)
	var rod: Variant = raw.get("rod")
	clean.rod = rod if rod is String and Rods.LIST.has(rod) else Rods.FIRST
	var growth: Variant = raw.get("growth")
	clean.growth = clampi(growth, 0, 2) if growth is int and Rods.LIST[clean.rod].get("special", "") == "grow" else 0
	if raw.has("character"):
		clean["character"] = Wardrobe.tidy(raw.character)
	return clean


static func character_of(card: Dictionary) -> Dictionary:
	var look: Dictionary = card.get("look", {})
	if look.has("character"):
		return Wardrobe.tidy(look.character)
	var old := Wardrobe.plain()
	old.fur = posmod(int(card.get("color", 0)), 6)
	return old


@rpc("any_peer", "reliable", "call_local")
func _look(look: Dictionary) -> void:
	var id := sender()
	if multiplayer.is_server() and roster.has(id):
		var clean := _tidy_look(look)
		roster[id]["look"] = clean
		if clean.has("character"):
			roster[id]["color"] = clean.character.fur
		_set_roster.rpc(roster)


# Packs kept by the server

func _can_send_profile() -> bool:
	var peer := multiplayer.multiplayer_peer
	return active and Save.guest and peer != null and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED and not multiplayer.is_server()


## Called when something in a lent pack changed. Sent at most every other second.
func keep_profile() -> void:
	if active and not multiplayer.is_server() and not _profile_due:
		_profile_due = true
		_profile_left = 2.0


@rpc("any_peer", "reliable")
func _profile(data: Dictionary, receipt := 0) -> void:
	if not multiplayer.is_server() or settings.keep_packs != "server" or not people.has(sender()) or profile_folder.is_empty():
		return
	var book := _world.isles.quests.authoritative_book(sender()) if _world != null else {}
	if book.is_empty():
		var kept: Variant = _read_profile(people[sender()].token)
		book = kept.get("islander_book", {}) if kept is Dictionary else {}
	data["islander_book"] = book
	if _world != null:
		data["neighbour_book"] = _world.neighbours.talk.server_book(sender())
	data["companion"] = Companion.tidy(data.get("companion"))
	data["pet_care"] = PetCatalogue.clean_care(data.get("pet_care"))
	data["pet_payment"] = PetPayments.tidy(data.get("pet_payment"))
	RaceProfile.tidy(data)
	if data.has("rods"):
		data.rods = Save.tidy_rods(data.rods)
		var rod: Variant = data.get("rod")
		data.rod = rod if rod is String and data.rods.has(rod) else Rods.FIRST
	var words := JSON.stringify(data)
	if words.length() > 400_000:
		return
	var path := profile_folder.path_join(people[sender()].token + ".json")
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f != null:
		f.store_string(words)
		var wrote := f.get_error() == OK
		f.close()
		if wrote and DirAccess.rename_absolute(path + ".tmp", path) == OK and receipt > 0:
			_profile_saved.rpc_id(sender(), receipt)


@rpc("authority", "reliable")
func _profile_saved(receipt: int) -> void:
	if receipt == _profile_waiting:
		_profile_waiting = 0


func _read_profile(token: String) -> Variant:
	var path := profile_folder.path_join(token + ".json")
	return JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null


# Running the place

func is_admin(id: int) -> bool:
	if id == 1:
		return true
	# By key, never by name: anyone can call themselves anything.
	return people.has(id) and Array(settings.admins).has(people[id].token)


func find(who: String) -> int:
	for id: int in roster:
		if roster[id].name.to_lower() == who.to_lower() or str(id) == who:
			return id
	return 0


func kick(id: int, why := "You were kicked") -> void:
	if roster.has(id) and id != 1:
		_turn_away(id, why)


func ban(id: int) -> void:
	if people.has(id):
		banned[people[id].token] = name_of(id)
		kick(id, "You're banned from this server")


func set_rule(key: String, value: Variant) -> void:
	if not multiplayer.is_server() or not Rules.DEFAULTS.has(key):
		return
	var r: Dictionary = Rules.now.duplicate()
	r[key] = value
	_rules.rpc(r)
	if not dedicated:
		# The world keeps it for next time.
		Save.world_rules[Save.world_slot - 1][key] = Rules.now[key]
		Save.touch()


@rpc("authority", "reliable", "call_local")
func _rules(value: Dictionary) -> void:
	Rules.apply(value)
	if _world != null:
		_world.on_rules()


## Asks every server mod. Stops at the first answer that isn't empty.
func ask_mods(what: String, with: Array = []) -> Variant:
	for s: ModScript in scripts + client_scripts:
		var answer: Variant = s.callv(what, with)
		if answer is bool and answer or answer is String and answer:
			return answer
	return null
