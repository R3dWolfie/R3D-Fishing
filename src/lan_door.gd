class_name LanDoor
extends Node
## Joining over the host's TCP port when the game's own UDP doesn't get through, as
## happens when a firewall on either computer lets one in and not the other. The game
## joins a post box on this computer, and TcpCarry takes each packet across.

const PATIENCE := 4000

var _carry: TcpCarry
var result := ""                 # "closed": no TCP; "old": TCP but no door; "open"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -100
	set_process(false)


## Opens the way to [host, port]. Returns the local port the game should join, or 0.
func open(where: Array) -> int:
	var host: String = await Net.status.number_of(str(where[0]))
	var tcp := StreamPeerTCP.new()
	var box := PacketPeerUDP.new()
	result = "closed"
	if host.is_empty() or tcp.connect_to_host(host, int(where[1])) != OK or box.bind(0, "127.0.0.1") != OK:
		return 0
	var until := Time.get_ticks_msec() + PATIENCE
	var asked := false
	var heard := ""
	while Time.get_ticks_msec() < until and is_inside_tree():
		await get_tree().process_frame
		tcp.poll()
		var status := tcp.get_status()
		if status != StreamPeerTCP.STATUS_CONNECTING and status != StreamPeerTCP.STATUS_CONNECTED:
			break
		if status != StreamPeerTCP.STATUS_CONNECTED:
			continue
		if not asked:
			asked = true
			result = "old"           # it answers; a host from before 0.10.1 just won't open
			tcp.put_data(TcpCarry.HELLO.to_utf8_buffer())
		# The host says nothing more until we send, so this is only its answer.
		var n := mini(tcp.get_available_bytes(), TcpCarry.OPEN.length() - heard.length())
		if n > 0:
			heard += tcp.get_utf8_string(n)
		if heard == TcpCarry.OPEN:
			result = "open"
			_carry = TcpCarry.new(tcp, box)
			set_process(true)
			return box.get_local_port()
	tcp.disconnect_from_host()
	box.close()
	return 0


func _process(_delta: float) -> void:
	if _carry != null and not _carry.carry():
		set_process(false)          # the game notices by itself that nobody answers


func _exit_tree() -> void:
	if _carry != null:
		_carry.carry()
		_carry.close()
