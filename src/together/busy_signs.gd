class_name BusySigns
extends Node3D
## A little sign over somebody who's writing or has a window open, so a friend who stands still
## isn't a riddle, and who's turning a crank, so their arms go round. Everyone says for
## themselves; it only changes what's drawn.

enum { FREE, WRITING, READING, CRANKING }

var together: Together
var kinds := {}                    # peer -> what they're busy with
var turned := -9.0                 # Clock.now when we last turned a crank
var _me := FREE
var _wait := 0.0
var _shown := {}                   # peer -> [Node3D, kind]

static var _book: ArrayMesh
static var _cloud: ArrayMesh
static var _dot: ArrayMesh


func _ready() -> void:
	Net.ended.connect(func(_why: String) -> void:
		kinds.clear()
		_me = FREE
		for peer: int in _shown:
			_shown[peer][0].queue_free()
		_shown.clear())
	Net.roster_changed.connect(func() -> void:
		_wait = 0.0
		if _me != FREE and Net.active and not multiplayer.get_peers().is_empty():
			_busy.rpc(_me)              # somebody new hears it too
		for peer: int in kinds.keys():
			if not Net.roster.has(peer):
				kinds.erase(peer))


func kind_of(peer: int) -> int:
	return kinds.get(peer, FREE)


@rpc("any_peer", "reliable")
func _busy(kind: int) -> void:
	var peer := multiplayer.get_remote_sender_id()
	if kind in [WRITING, READING, CRANKING] and Net.roster.has(peer):
		kinds[peer] = kind
	else:
		kinds.erase(peer)


func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0 and Net.active and together.world.me != null:
		_wait = 0.25
		var now := CRANKING if absf(Clock.now - turned) < 0.5 else FREE
		if Controls.menu_open:
			var field := get_viewport().gui_get_focus_owner()
			now = WRITING if field is LineEdit else READING
		if now != _me:
			_me = now
			if not multiplayer.get_peers().is_empty():
				_busy.rpc(now)
	if Net.dedicated or DisplayServer.get_name() == "headless":
		return
	for peer: int in _shown.keys():
		if kinds.get(peer, FREE) != _shown[peer][1] or not together.world.players.has(peer):
			_shown[peer][0].queue_free()
			_shown.erase(peer)
	for peer: int in kinds:
		var p: Player = together.world.players.get(peer)
		if p == null or p.local or kinds[peer] == CRANKING:
			continue
		if not _shown.has(peer):
			var node := _sign(kinds[peer])
			add_child(node)
			_shown[peer] = [node, kinds[peer]]
		var root: Node3D = _shown[peer][0]
		root.visible = not Controls.clean
		root.global_position = p.global_position + Vector3.UP * (2.42 + 0.03 * sin(Clock.now * 2.0 + peer))
		var cam := get_viewport().get_camera_3d()
		if cam != null:
			var to := cam.global_position - root.global_position
			root.rotation.y = atan2(-to.x, -to.z)
		if kinds[peer] == WRITING:
			for i in 3:
				root.get_child(1 + i).position.y = 0.035 * maxf(0.0, sin(Clock.now * 5.0 - i * 0.9))
		else:
			root.rotation.z = 0.05 * sin(Clock.now * 1.7)


## Who else has their paws on this crank.
func at_crank(at: Vector3) -> String:
	for peer: int in kinds:
		var p: Player = together.world.players.get(peer)
		if kinds[peer] == CRANKING and p != null and not p.local and p.global_position.distance_squared_to(at) < 6.5:
			return Net.name_of(peer)
	return ""


static func _part(root: Node3D, mesh: Mesh, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = Critter.felt()
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


## Seen from the front, which is -Z.
static func _sign(kind: int) -> Node3D:
	var root := Node3D.new()
	if kind == READING:
		_part(root, book(), Vector3.ZERO)
		return root
	_part(root, cloud(), Vector3.ZERO)
	for i in 3:
		_part(root, dot(), Vector3(-0.085 + 0.085 * i, 0, -0.075))
	return root


static func dot() -> ArrayMesh:
	if _dot == null:
		var k := Soft.new()
		k.ball(Vector3.ZERO, Vector3.ONE * 0.026, Color("5f4b56"))
		_dot = k.commit()
	return _dot


static func cloud() -> ArrayMesh:
	if _cloud == null:
		var k := Soft.new()
		var paper := MeshKit.glow(Color("fff3da"), 0.12)
		k.ball(Vector3.ZERO, Vector3(0.20, 0.115, 0.06), paper, Basis.IDENTITY, 10)
		k.ball(Vector3(-0.105, -0.015, 0), Vector3(0.11, 0.085, 0.055), paper)
		k.ball(Vector3(0.115, -0.01, 0), Vector3(0.11, 0.09, 0.055), paper)
		k.drop(Vector3(0.03, -0.06, 0), Vector3(-0.02, -0.19, 0), 0.05, 0.035, paper)
		_cloud = k.commit()
	return _cloud


## A small round-cornered book, held open.
static func book() -> ArrayMesh:
	if _book == null:
		var k := Soft.new()
		for s: float in [-1.0, 1.0]:
			var lean := Basis(Vector3.UP, 0.42 * s)
			k.ball(Vector3(0.108 * s, 0, 0.024), Vector3(0.128, 0.142, 0.018), Color("c86a52"), lean, 8)
			k.ball(Vector3(0.090 * s, 0.004, 0.004), Vector3(0.092, 0.110, 0.018), MeshKit.glow(Color("fff3da"), 0.12), lean, 8)
			for i in 3:
				var y := 0.045 - i * 0.042
				k.limb(Vector3(0.050 * s, y, -0.022), Vector3(0.128 * s, y, 0.012), 0.0065, 0.0065, Color("b9a184"), true, 6)
		k.limb(Vector3(0, -0.105, 0.03), Vector3(0, 0.105, 0.03), 0.026, 0.026, Color("a9523f"))
		_book = k.commit()
	return _book
