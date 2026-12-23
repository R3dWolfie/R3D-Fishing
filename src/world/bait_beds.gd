class_name BaitBeds
extends Node3D
## Glow bait growing on the sea floor. The deeper you go, the more there is.

const REGROW := 100.0
const REACH := 2.6

signal taken_by_me()

var world: World
var spots := PackedVector3Array()
var _plants: Array[Node3D] = []
var _left: Array[float] = []      # host: seconds until it regrows, 0 = ready
var _hauls := {}
var _last_pick := {}
var _look_left := 0.0


func _ready() -> void:
	var places: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/map/places.json"))
	for b: Array in places.bait:
		spots.append(Vector3(b[0], world.terrain.height(b[0], b[1]), b[1]))
	var kit := MeshKit.new()
	kit.rod(Vector3.ZERO, Vector3(0.05, 0.5, 0), 0.07, 0.04, 5, Color("6b5a3a"))
	for i in 5:
		var a := i * TAU / 5.0
		kit.fin(Vector3(0, 0.05, 0), Vector3(cos(a) * 0.5, 0.35, sin(a) * 0.5), Vector3(cos(a + 0.5) * 0.2, 0.05, sin(a + 0.5) * 0.2), Color("8a7a44"))
	kit.blob(Vector3(0.05, 0.68, 0), Vector3(0.2, 0.24, 0.2), MeshKit.glow(Color("ffb52e"), 1.0), 5, 7)
	var mesh := kit.commit()
	var mat := Scenery.material()
	for p in spots:
		var node := MeshInstance3D.new()
		node.mesh = mesh
		node.material_override = mat
		node.position = p
		node.scale = Vector3.ONE * 1.2
		add_child(node)
		var light := OmniLight3D.new()
		light.light_color = Color("ffb84a")
		light.omni_range = 6.0
		light.light_energy = 1.5
		light.position = Vector3(0, 1.0, 0)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 35.0
		light.distance_fade_length = 10.0
		node.add_child(light)
		_plants.append(node)
		_left.append(0.0)


var hidden := {}                 # under or in a room, where nobody can take it


func make_room(i: int, free: bool) -> void:
	if free == not hidden.has(i):
		return
	if free:
		hidden.erase(i)
	else:
		hidden[i] = true
	_plants[i].scale = Vector3.ONE * (1.2 if free else 0.001)
	_plants[i].get_child(0).visible = free


func nearest_ready(to: Vector3) -> int:
	var best := -1
	var best_d := REACH
	for i in spots.size():
		var d := (spots[i] + Vector3(0, 0.7, 0)).distance_to(to)
		if _plants[i].visible and d < best_d and not hidden.has(i):
			best = i
			best_d = d
	return best


func _physics_process(delta: float) -> void:
	if Net.active and multiplayer.is_server():
		skip(delta)
		_look_left -= delta
		if _look_left <= 0.0:
			_look_left = 0.25
			for peer: int in _hauls.keys():
				var p: Player = world.players.get(peer)
				if p == null or not world.base.is_wet((p.global_position if p.local else p.net_position) + Vector3.UP * Player.EYE):
					_hauls.erase(peer)
			for peer: int in _last_pick.keys():
				if not world.players.has(peer):
					_last_pick.erase(peer)


## Host: let time pass for everything growing back.
func skip(seconds: float) -> void:
	for i in _left.size():
		if _left[i] > 0.0:
			_left[i] -= seconds
			if _left[i] <= 0.0:
				_left[i] = 0.0
				_set_ready.rpc(i, true)


func reset() -> void:
	_hauls.clear()
	_last_pick.clear()
	for i in spots.size():
		_left[i] = 0.0
		_plants[i].visible = true


func send_all_to(peer: int) -> void:
	for i in spots.size():
		if _left[i] > 0.0:
			_set_ready.rpc_id(peer, i, false)


@rpc("any_peer", "reliable", "call_local")
func request_take(i: int, level := 0) -> void:
	if not multiplayer.is_server() or i < 0 or i >= spots.size() or _left[i] > 0.0 or hidden.has(i):
		return
	var p: Player = world.players.get(Net.sender())
	if p == null or level < 0 or level >= GearSteps.steps("dive_bag").size():
		return
	var eye := (p.global_position if p.local else p.net_position) + Vector3.UP * Player.EYE
	var gathered: int = _hauls.get(p.id, 0)
	if eye.distance_to(spots[i] + Vector3.UP * 0.7) > REACH + 1.1 or gathered >= GearSteps.value("dive_bag", level):
		return
	if Clock.now < float(_last_pick.get(p.id, -1.0)) + 0.25:
		return
	_last_pick[p.id] = Clock.now
	_hauls[p.id] = gathered + 1
	_left[i] = REGROW
	_set_ready.rpc(i, false)
	_give.rpc_id(p.id)


@rpc("authority", "reliable", "call_local")
func _set_ready(i: int, ready_now: bool) -> void:
	_plants[i].visible = ready_now


@rpc("authority", "reliable", "call_local")
func _give() -> void:
	taken_by_me.emit()


func nearest_to(at: Vector3) -> int:
	var best := 0
	for i in spots.size():
		if spots[i].distance_to(at) < spots[best].distance_to(at):
			best = i
	return best
