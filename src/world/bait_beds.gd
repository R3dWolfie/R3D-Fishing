class_name BaitBeds
extends Node3D
## Glow bait growing on the sea floor. The deeper you go, the more there is.

## Depth from, depth to, how many, how far to either side of the pier.
const BANDS := [[-12.0, -24.0, 6, 24.0], [-24.0, -42.0, 10, 55.0], [-42.0, -63.0, 14, 75.0]]
const REGROW := 100.0
const REACH := 2.6

signal taken_by_me()

var world: World
var spots := PackedVector3Array()
var _plants: Array[Node3D] = []
var _left: Array[float] = []      # host: seconds until it regrows, 0 = ready
var _t := 0.0


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 404
	for band: Array in BANDS:
		var placed := 0
		for attempt in 6000:
			if placed >= band[2]:
				break
			var p := Vector3(rng.randf_range(-band[3], band[3]), 0, rng.randf_range(-145, -50))
			p.y = world.terrain.height(p.x, p.z)
			if p.y > band[0] or p.y < band[1] or world.terrain.slope(p.x, p.z) > 3.2:
				continue
			var crowded := false
			for s in spots:
				crowded = crowded or s.distance_to(p) < 6.0
			if crowded:
				continue
			spots.append(p)
			placed += 1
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


func nearest_ready(to: Vector3) -> int:
	var best := -1
	var best_d := REACH
	for i in spots.size():
		var d := (spots[i] + Vector3(0, 0.7, 0)).distance_to(to)
		if _plants[i].visible and d < best_d:
			best = i
			best_d = d
	return best


func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	for i in _left.size():
		if _left[i] > 0.0:
			_left[i] -= delta
			if _left[i] <= 0.0:
				_left[i] = 0.0
				_set_ready.rpc(i, true)


func reset() -> void:
	for i in spots.size():
		_left[i] = 0.0
		_plants[i].visible = true


func send_all_to(peer: int) -> void:
	for i in spots.size():
		if _left[i] > 0.0:
			_set_ready.rpc_id(peer, i, false)


@rpc("any_peer", "reliable", "call_local")
func request_take(i: int) -> void:
	if not multiplayer.is_server() or i < 0 or i >= spots.size() or _left[i] > 0.0:
		return
	var p: Player = world.players.get(Net.sender())
	if p == null or p.global_position.distance_to(spots[i]) > REACH + 3.0:
		return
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
