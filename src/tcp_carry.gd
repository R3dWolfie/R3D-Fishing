class_name TcpCarry
extends RefCounted
## Carries the game's UDP packets over one TCP connection, each with its length in two
## bytes in front. Firewalls often let a game's TCP in and drop its UDP; this way the
## game on each end still only talks to a post box on its own computer.

const HELLO := "fishing door\n"
const OPEN := "open\n"
const MOST_WAITING := 1 << 20    # bytes the other end hasn't taken yet before we give up

var tcp: StreamPeerTCP
var box: PacketPeerUDP
var game := ["", 0]              # where the game on this computer answers from
var _in := PackedByteArray()
var _out := PackedByteArray()


func _init(stream: StreamPeerTCP, post_box: PacketPeerUDP, local_game := ["", 0]) -> void:
	tcp = stream
	box = post_box
	game = local_game
	tcp.set_no_delay(true)


## Moves what's waiting both ways. False once the connection is gone.
func carry() -> bool:
	tcp.poll()
	if tcp.get_status() != StreamPeerTCP.STATUS_CONNECTED:
		return false
	while box.get_available_packet_count() > 0:
		var packet := box.get_packet()
		if box.get_packet_ip() != "127.0.0.1" or packet.size() > 0xFFFF:
			continue
		if game[1] == 0 or game[0] != "127.0.0.1":
			game = ["127.0.0.1", box.get_packet_port()]
		_out.append(packet.size() >> 8)
		_out.append(packet.size() & 0xFF)
		_out.append_array(packet)
	if _out.size() > MOST_WAITING:
		return false
	if not _out.is_empty():
		var sent: Array = tcp.put_partial_data(_out)
		if sent[0] != OK:
			return false
		if sent[1] > 0:
			_out = _out.slice(sent[1])
	var waiting := tcp.get_available_bytes()
	if waiting > 0:
		var got: Array = tcp.get_partial_data(waiting)
		if got[0] != OK:
			return false
		_in.append_array(got[1])
	var at := 0
	while _in.size() - at >= 2:
		var size := (_in[at] << 8) | _in[at + 1]
		if _in.size() - at - 2 < size:
			break
		if game[1] != 0:
			box.set_dest_address(game[0], game[1])
			box.put_packet(_in.slice(at + 2, at + 2 + size))
		at += 2 + size
	if at > 0:
		_in = _in.slice(at)
	return true


func close() -> void:
	tcp.disconnect_from_host()
	box.close()
