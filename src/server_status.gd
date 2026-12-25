class_name ServerStatus
extends Node
## Answers "who are you and who's on?" for the server list. Same port number as
## the game, over TCP. Also finds servers on the home network.

const LAN_PORT := 9895
const ASK := "fishing?"
const PATIENCE := 4.0
const MOST := 40

var _door := TCPServer.new()
var _callers: Array = []         # [{peer, left, heard}]
var _ears := PacketPeerUDP.new()
var _port := 0
var _game_port := 0
var _doors := {}                 # post box port -> {carry, address}: players coming in over TCP


var public_list := "https://fishing.r3dwolfie.com/servers.json"

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


## `game_port` is where the game itself listens, if not on the same number.
func open(port: int, game_port := 0) -> void:
	_port = port
	_game_port = game_port if game_port > 0 else port
	if _door.listen(port) != OK:
		push_warning("No status on TCP %d, the server list won't see this one" % port)
	_ears.bind(LAN_PORT)            # only one server per computer gets this; that's fine


func close() -> void:
	_door.stop()
	_ears.close()
	_callers.clear()
	for d: Dictionary in _doors.values():
		d.carry.close()
	_doors.clear()


## Where a player who came in over TCP really is, by the post box port the game sees.
func door_address(box_port: int) -> String:
	return _doors[box_port].address if _doors.has(box_port) else ""


static func card() -> Dictionary:
	var names: Array = []
	for id: int in Net.roster:
		if names.size() < 20:
			names.append(Net.name_of(id))
	return {"game": "fishing", "version": Net.VERSION, "game_version": ProjectSettings.get_setting("application/config/version", ""),
		"name": str(Net.settings.name).left(60), "message": str(Net.settings.message).left(160), "players": Net.roster.size(), "max": Net.settings.max_players,
		"names": names, "locked": not str(Net.settings.password).is_empty(), "day": Clock.day(), "port": int(Net.settings.port),
		"mods": Mods.active.map(func(m: Dictionary) -> String: return m.name).slice(0, 40)}


func _process(delta: float) -> void:
	if _door.is_listening():
		while _door.is_connection_available():
			var peer := _door.take_connection()
			if _callers.size() < MOST:
				_callers.append({"peer": peer, "left": PATIENCE, "heard": ""})
			else:
				peer.disconnect_from_host()
		for c: Dictionary in _callers.duplicate():
			var peer: StreamPeerTCP = c.peer
			peer.poll()
			c.left -= delta
			if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED or c.left <= 0.0:
				peer.disconnect_from_host()
				_callers.erase(c)
				continue
			if c.has("done"):
				continue              # give the answer a moment to get there
			var n := mini(peer.get_available_bytes(), 64)
			if n > 0:
				c.heard = (c.heard + peer.get_utf8_string(n)).left(64)
				if c.heard.begins_with(ASK):
					peer.put_data((JSON.stringify(card()) + "\n").to_utf8_buffer())
					c["done"] = true
					c.left = 0.5
				elif c.heard == TcpCarry.HELLO:
					_callers.erase(c)
					_let_in(peer)
	for box_port: int in _doors.keys():
		var d: Dictionary = _doors[box_port]
		if not d.carry.carry():
			d.carry.close()
			_doors.erase(box_port)
	while _ears.is_bound() and _ears.get_available_packet_count() > 0:
		var said := _ears.get_packet()
		# The question has to be as long as the answer may be, so this can't be used
		# to flood somebody else.
		if said.size() >= 1100 and said.slice(0, ASK.length()).get_string_from_utf8() == ASK:
			_ears.set_dest_address(_ears.get_packet_ip(), _ears.get_packet_port())
			var answer := card()
			answer.erase("mods")
			answer.names = answer.names.slice(0, 5)
			_ears.put_packet(JSON.stringify(answer).to_utf8_buffer().slice(0, 1000))


## Someone whose UDP doesn't get through comes in over this TCP connection instead. Their
## packets reach our game from a post box on this computer.
func _let_in(peer: StreamPeerTCP) -> void:
	var box := PacketPeerUDP.new()
	if _doors.size() >= mini(MOST, int(Net.settings.max_players) + 4) or box.bind(0, "127.0.0.1") != OK:
		peer.disconnect_from_host()
		return
	peer.put_data(TcpCarry.OPEN.to_utf8_buffer())
	_doors[box.get_local_port()] = {"carry": TcpCarry.new(peer, box, ["127.0.0.1", _game_port]), "address": peer.get_connected_host()}


## Looks at one server. Returns its card with "ping", or {"error": ...}.
func look_at(address: String, patience := 3500) -> Dictionary:
	var web := Net.web_way(address)
	if web:
		return _card_of(await _fetch(WebDoor.card_page(web)), -1)
	var parts := Net.split_address(address)
	var host := await number_of(parts[0])
	var peer := StreamPeerTCP.new()
	var began := Time.get_ticks_msec()
	if host.is_empty() or peer.connect_to_host(host, parts[1]) != OK:
		return {"error": "That address doesn't work"}
	var heard := ""
	var asked := false
	var ping := 0
	while Time.get_ticks_msec() - began < patience:
		await get_tree().process_frame
		peer.poll()
		match peer.get_status():
			StreamPeerTCP.STATUS_CONNECTED:
				if not asked:
					asked = true
					ping = Time.get_ticks_msec() - began
					peer.put_data(ASK.to_utf8_buffer())
				var n := peer.get_available_bytes()
				if n > 0:
					heard += peer.get_utf8_string(mini(n, 20000))
				if heard.ends_with("\n") or heard.length() > 20000:
					break
			StreamPeerTCP.STATUS_ERROR, StreamPeerTCP.STATUS_NONE:
				break
	peer.disconnect_from_host()
	return _card_of(JSON.parse_string(heard) if heard else null, ping)


## What we take from a server's answer. `ping` is -1 when it says nothing about the game.
static func _card_of(data: Variant, ping: int) -> Dictionary:
	if data is not Dictionary or data.get("game") != "fishing":
		return {"error": "No answer"}
	var release: Variant = data.get("game_version")
	return {"name": Mods.text(data.get("name"), "A server", 60), "message": Mods.text(data.get("message"), "", 160), "players": int(ModModel.num(data.get("players"), 0)), "max": int(ModModel.num(data.get("max"), 0)), "locked": data.get("locked") == true,
		"game_version": release if valid_release(release) else "",
		"version": int(ModModel.num(data.get("version"), 0)), "day": int(ModModel.num(data.get("day"), 1)), "ping": ping, "names": Array(data.names).map(func(v: Variant) -> String: return Mods.text(v, "", 16)) if data.get("names") is Array else [], "mods": Array(data.mods).map(func(v: Variant) -> String: return Mods.text(v, "", 40)) if data.get("mods") is Array else []}


## Looks up a name without holding up the game. "" if nobody has it.
func number_of(host: String) -> String:
	if host.is_valid_ip_address():
		return host
	var question := IP.resolve_hostname_queue_item(host)
	if question == IP.RESOLVER_INVALID_ID:
		return ""
	var until := Time.get_ticks_msec() + 4000
	while IP.get_resolve_item_status(question) == IP.RESOLVER_STATUS_WAITING and Time.get_ticks_msec() < until:
		await get_tree().process_frame
	var found := IP.get_resolve_item_address(question) if IP.get_resolve_item_status(question) == IP.RESOLVER_STATUS_DONE else ""
	IP.erase_resolve_item(question)
	return found


static func valid_release(release: Variant) -> bool:
	return release is String and release.length() <= 80 and RegEx.create_from_string(
		"\\A(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\.(0|[1-9][0-9]*)\\z").search(release) != null


## A small page of JSON from a site, or null.
func _fetch(page: String) -> Variant:
	var ask := HTTPRequest.new()
	ask.timeout = 6.0
	ask.body_size_limit = 16 * 1024
	add_child(ask)
	var out: Variant = null
	while Engine.get_process_frames() < 3:
		await get_tree().process_frame        # the first frame counts all the loading as its own time, and the question would run out at once
	if ask.request(page) == OK:
		var answer: Array = await ask.request_completed
		if answer[0] == HTTPRequest.RESULT_SUCCESS and answer[1] == 200:
			out = JSON.parse_string((answer[3] as PackedByteArray).get_string_from_utf8())
	ask.queue_free()
	return out


## Servers that are open to everyone, from a small list on the site. No list, no servers:
## playing never waits for it.
func public_ones() -> Array:
	if Net.dedicated or Updates.relaunching or public_list.is_empty():
		return []
	var out := tidy_public(await _fetch(public_list))
	for s: Dictionary in out:
		# Straight to the server is quicker than through a website, where that works.
		if s.has("direct") and not (await look_at(s.direct, 1200)).has("error"):
			s.address = s.direct
	return out


static func tidy_public(raw: Variant) -> Array:
	var out: Array = []
	if raw is Dictionary and raw.get("servers") is Array:
		for s: Variant in raw.servers.slice(0, 20):
			if s is Dictionary and s.get("address") is String and s.get("name") is String and Net.valid_join_address(s.address):
				var one := {"address": s.address, "known_as": s.address, "name": s.name.strip_edges().left(40), "public": true}
				if s.get("direct") is String and Net.valid_join_address(s.direct) and not WebDoor.is_web(s.direct):
					one["direct"] = s.direct
				out.append(one)
	return out


## Asks the home network. Returns [{address, name}] after a short wait.
func look_around() -> Array:
	var question := ASK.to_utf8_buffer()
	question.resize(1150)
	# A firewall lets an answer in only from somebody we spoke to ourselves, and a shout to
	# everyone doesn't count. So after the shout, ask each computer on the home network.
	var all := PackedStringArray(["255.255.255.255", "127.0.0.1"])
	all.append_array(neighbours(IP.get_local_addresses()))
	# Questions to computers that aren't there stay in a socket for seconds, and a full one
	# holds up the whole game. So no socket gets many.
	var doors: Array[PacketPeerUDP] = []
	for start in range(0, all.size(), 50):
		var udp := PacketPeerUDP.new()
		udp.set_broadcast_enabled(start == 0)
		if udp.bind(0) != OK:
			continue
		doors.append(udp)
		for to in all.slice(start, start + 50):
			udp.set_dest_address(to, LAN_PORT)
			udp.put_packet(question)
		await get_tree().process_frame
	var out: Array = []
	var until := Time.get_ticks_msec() + 800
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		for udp in doors:
			for i in 60:
				if udp.get_available_packet_count() <= 0:
					break
				var data: Variant = JSON.parse_string(udp.get_packet().get_string_from_utf8())
				if data is Dictionary and data.get("game") == "fishing":
					var at := "%s:%d" % [udp.get_packet_ip(), int(ModModel.num(data.get("port"), Net.PORT, 1, 65535))]
					_note(out, {"address": at, "name": Mods.text(data.get("name"), "A server", 60), "card": data})
	for udp in doors:
		udp.close()
	return out


## One server can answer from several networks, a VPN for example. Word for word the same
## answer is the same server, and the home address is the better one.
static func _note(list: Array, found: Dictionary) -> void:
	for s: Dictionary in list:
		if s.address == found.address:
			return
		if s.card == found.card:
			if found.address.begins_with("192.168."):
				s.address = found.address
			return
	list.append(found)


## Everyone else on the same home networks: the last number from 1 to 254. Two at most.
static func neighbours(mine: PackedStringArray) -> PackedStringArray:
	var out := PackedStringArray()
	var nets := PackedStringArray()
	for ip in mine:
		if not ip.is_valid_ip_address() or ip.contains(":"):
			continue
		var n := ip.split(".")
		# Home networks only. 100.64 and friends belong to VPNs, 172.17 to containers.
		if not (ip.begins_with("192.168.") or ip.begins_with("10.")):
			continue
		var net := "%s.%s.%s." % [n[0], n[1], n[2]]
		if nets.has(net) or nets.size() >= 2:
			continue
		nets.append(net)
		for i in range(1, 255):
			if net + str(i) != ip:
				out.append(net + str(i))
	return out
