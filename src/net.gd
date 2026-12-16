extends Node
## Starting, joining and leaving a session, and the list of who is in it.
## The host runs the fish and the thing in the trench; players move themselves.

signal started
signal ended(reason: String)
signal roster_changed

const PORT := 24565
const MAX_PLAYERS := 4
const VERSION := 2

var active := false
var roster := {}    # peer id -> {name, color}


func _ready() -> void:
	multiplayer.peer_disconnected.connect(_on_peer_left)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void: leave("Could not reach that host"))
	multiplayer.server_disconnected.connect(func() -> void: leave("The host left"))


func my_id() -> int:
	return multiplayer.get_unique_id()


func sender() -> int:
	var id := multiplayer.get_remote_sender_id()
	return id if id != 0 else my_id()


func play_solo() -> void:
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	_begin_as_host()


func host(port := PORT) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return "Could not open port %d" % port
	multiplayer.multiplayer_peer = peer
	_begin_as_host()
	return ""


func join(address: String) -> String:
	var ip := address.strip_edges()
	var port := PORT
	if ip.count(":") == 1:
		port = ip.get_slice(":", 1).to_int()
		ip = ip.get_slice(":", 0)
	if ip.is_empty():
		ip = "127.0.0.1"
	var peer := ENetMultiplayerPeer.new()
	if peer.create_client(ip, port) != OK:
		return "That address doesn't work"
	multiplayer.multiplayer_peer = peer
	return ""


func leave(reason := "") -> void:
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	active = false
	roster.clear()
	ended.emit(reason)


## Tell everyone how our rod looks now.
func show_look() -> void:
	if active:
		_look.rpc_id(1, Save.look())


@rpc("any_peer", "reliable", "call_local")
func _look(look: Dictionary) -> void:
	var id := sender()
	if multiplayer.is_server() and roster.has(id):
		roster[id]["look"] = {"charms": Array(look.get("charms", [])).slice(0, 3), "paint": Array(look.get("paint", [])).slice(0, 2)}
		_set_roster.rpc(roster)


func name_of(id: int) -> String:
	return roster.get(id, {}).get("name", "Someone")


func _begin_as_host() -> void:
	roster = {1: {"name": Save.player_name, "color": Save.color}}
	active = true
	started.emit()
	roster_changed.emit()


func _on_connected() -> void:
	_hello.rpc_id(1, VERSION, Save.player_name, Save.color)


func _on_peer_left(id: int) -> void:
	if active and multiplayer.is_server() and roster.erase(id):
		_set_roster.rpc(roster)


@rpc("any_peer", "reliable")
func _hello(version: int, who: String, color: int) -> void:
	if not multiplayer.is_server() or not active:
		return
	var id := sender()
	if version != VERSION:
		_refuse.rpc_id(id, "The host has a different version of the game")
		return
	var clean := who.strip_edges().left(16)
	roster[id] = {"name": clean if clean else "Angler", "color": color}
	_set_roster.rpc(roster)


@rpc("authority", "reliable")
func _refuse(reason: String) -> void:
	leave.call_deferred(reason)


@rpc("authority", "reliable", "call_local")
func _set_roster(value: Dictionary) -> void:
	roster = value
	if not active:
		active = true
		started.emit()
	roster_changed.emit()
