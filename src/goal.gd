class_name Goal
extends Node3D
## What it's all for: find the four lens pieces and light the lighthouse again.

signal found(piece: int, who: String)
signal lit(who: String)

var world: World
var have: Array = [false, false, false, false]
var burning := false
var _nodes: Array[Node3D] = []


func _ready() -> void:
	var kit := MeshKit.new()
	kit.blob(Vector3.ZERO, Vector3(0.5, 0.75, 0.22), MeshKit.glow(Color("fff0b8"), 0.8), 4, 6)
	kit.blob(Vector3(0.1, 0.1, 0.1), Vector3(0.3, 0.45, 0.2), MeshKit.glow(Color("ffffff"), 1.0), 4, 5)
	var mesh := kit.commit()
	for l: Dictionary in SeaMap.LENS:
		var at: Vector2 = l.at
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = Scenery.material()
		node.position = Vector3(at.x, world.terrain.height(at.x, at.y) + 1.6, at.y)
		add_child(node)
		var light := OmniLight3D.new()
		light.light_color = Color("fff0b8")
		light.omni_range = 14.0
		light.light_energy = 2.5
		node.add_child(light)
		_nodes.append(node)


func _process(delta: float) -> void:
	for n in _nodes:
		n.rotate_y(delta * 0.8)


func count() -> int:
	return have.count(true)


func lens_near(at: Vector3) -> int:
	for i in _nodes.size():
		if not have[i] and _nodes[i].position.distance_to(at) < 3.2:
			return i
	return -1


func reset() -> void:
	_apply([false, false, false, false], false)


func load_state(state: Dictionary) -> void:
	_apply(state.get("have", have), state.get("burning", false))


func save_state() -> Dictionary:
	return {"have": have.duplicate(), "burning": burning}


func send_to(peer: int) -> void:
	_set_state.rpc_id(peer, have, burning)


func _apply(pieces: Array, on: bool) -> void:
	have = pieces.duplicate()
	burning = on
	for i in _nodes.size():
		_nodes[i].visible = not have[i]
	world.scenery.beam.visible = on


@rpc("authority", "reliable", "call_local")
func _set_state(pieces: Array, on: bool) -> void:
	_apply(pieces, on)


@rpc("authority", "reliable", "call_local")
func _tell_found(i: int, peer: int) -> void:
	if world.me != null:
		Save.tally_most("lens", count())
	found.emit(i, Net.name_of(peer))


@rpc("authority", "reliable", "call_local")
func _tell_lit(peer: int) -> void:
	lit.emit(Net.name_of(peer))


@rpc("any_peer", "reliable", "call_local")
func request_lens(i: int) -> void:
	if not multiplayer.is_server() or i < 0 or i >= have.size() or have[i]:
		return
	have[i] = true
	_set_state.rpc(have, burning)
	_tell_found.rpc(i, Net.sender())


@rpc("any_peer", "reliable", "call_local")
func request_light() -> void:
	if multiplayer.is_server() and count() == 4 and not burning:
		_set_state.rpc(have, true)
		_tell_lit.rpc(Net.sender())
