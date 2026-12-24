class_name WebDoor
extends Node
## Joining through a website, for servers whose router lets nothing in. The game talks to a
## little post box on this computer, and every packet it drops there goes over a web socket
## to tools/web_door.py on the other side. Nothing else in the game knows the difference.

const PATIENCE := 8000

var _web := WebSocketPeer.new()
var _box := PacketPeerUDP.new()
var _game := ["", 0]             # where our own game answers from


static func is_web(address: String) -> bool:
	return address.begins_with("wss://") or address.begins_with("ws://")


## The page that says who's on.
static func card_page(address: String) -> String:
	return address.replace("wss://", "https://").replace("ws://", "http://")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	set_process(false)


## Opens the way. Returns the local port the game should join, or 0.
func open(address: String) -> int:
	_web.inbound_buffer_size = 1 << 20
	_web.outbound_buffer_size = 1 << 19
	_web.max_queued_packets = 8192
	_web.handshake_headers = PackedStringArray(["User-Agent: %s" % AppName.NAME])
	if _web.connect_to_url(address) != OK or _box.bind(0, "127.0.0.1") != OK:
		return 0
	var until := Time.get_ticks_msec() + PATIENCE
	while _web.get_ready_state() == WebSocketPeer.STATE_CONNECTING and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		_web.poll()
	if _web.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return 0
	_web.set_no_delay(true)
	set_process(true)
	return _box.get_local_port()


func _process(_delta: float) -> void:
	carry()


func carry() -> void:
	_web.poll()
	if _web.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return                  # the game notices by itself that nobody answers
	while _box.get_available_packet_count() > 0:
		var packet := _box.get_packet()
		if _box.get_packet_ip() != "127.0.0.1":
			continue
		_game = [_box.get_packet_ip(), _box.get_packet_port()]
		_web.send(packet)
	if _game[1] != 0:
		_box.set_dest_address(_game[0], _game[1])
		while _web.get_available_packet_count() > 0:
			_box.put_packet(_web.get_packet())


func _exit_tree() -> void:
	carry()
	_web.close()
	_box.close()
