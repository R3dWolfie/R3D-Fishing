class_name World
extends Node3D
## The bay, everyone in it, and the messages that keep them in step.

signal blacked_out(reason: String)
signal back_on_pier()

const SEND_EVERY := 0.05

var terrain := Terrain.new()
var ocean := Ocean.new()
var scenery := Scenery.new()
var mood := Mood.new()
var beds := BaitBeds.new()
var shoal := Shoal.new()
var lurker := Lurker.new()
var players := {}               # peer id -> Player
var me: Player
var menu_camera := Camera3D.new()
var _send_left := 0.0
var _menu_t := 0.0


func _ready() -> void:
	terrain.name = "Terrain"
	ocean.name = "Ocean"
	scenery.name = "Scenery"
	mood.name = "Mood"
	beds.name = "BaitBeds"
	shoal.name = "Shoal"
	lurker.name = "Lurker"
	scenery.terrain = terrain
	beds.world = self
	shoal.world = self
	lurker.world = self
	for n: Node in [terrain, ocean, scenery, mood, beds, shoal, lurker]:
		add_child(n)
	menu_camera.fov = 60.0
	menu_camera.far = 900.0
	add_child(menu_camera)
	menu_camera.make_current()
	shoal.fish_hooked.connect(lurker.on_fish_hooked)
	lurker.bit_me.connect(func() -> void:
		if me != null:
			me.shake = 1.6
			me.black_out("Something bit you"))
	lurker.roared.connect(func() -> void:
		if me != null and me.depth > 6.0:
			me.shake = maxf(me.shake, 0.7))
	Net.started.connect(_on_started)
	Net.ended.connect(_on_ended)
	Net.roster_changed.connect(_sync_players)


func _on_started() -> void:
	_sync_players()
	if multiplayer.is_server():
		lurker.reset()
		beds.reset()
		shoal.start()
	else:
		_ask_for_world.rpc_id(1)


func _on_ended(_reason: String) -> void:
	for p: Player in players.values():
		p.queue_free()
	players.clear()
	me = null
	shoal.clear()
	beds.reset()
	menu_camera.make_current()


func _sync_players() -> void:
	for id: int in players.keys():
		if not Net.roster.has(id):
			players[id].queue_free()
			players.erase(id)
	for id: int in Net.roster:
		if players.has(id):
			continue
		var p := Player.new()
		p.setup(id, id == Net.my_id(), self)
		p.position = _spawn_point(id)
		p.net_position = p.position
		add_child(p)
		players[id] = p
		if p.local:
			me = p
			p.camera.make_current()
			p.blacked_out.connect(_on_black_out)


func _spawn_point(id: int) -> Vector3:
	var slot := Net.roster.keys().find(id)
	return Scenery.SPAWN + Vector3(-0.8 + 1.6 * (slot % 2), 0, slot * 1.2)


func _on_black_out(reason: String) -> void:
	blacked_out.emit(reason)
	var who := me
	await get_tree().create_timer(2.2).timeout
	if not is_instance_valid(who) or who != me:
		return
	who.teleport(_spawn_point(who.id))
	who.swimming = false
	who.oxygen = Save.tank_seconds()
	who.lamp = false
	who.frozen = false
	back_on_pier.emit()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == menu_camera:
		_menu_t += delta * 0.06
		menu_camera.position = Vector3(24.0 + sin(_menu_t) * 4.0, 6.5, -62.0 + cos(_menu_t) * 4.0)
		menu_camera.look_at(Vector3(-4, 2.5, -30))
	if cam != null:
		mood.apply(cam.global_position)
	if me == null or not Net.active:
		return
	_send_left -= delta
	if _send_left <= 0.0:
		_send_left = SEND_EVERY
		if multiplayer.get_peers().size() > 0:
			_player_state.rpc(me.global_position, me.yaw, me.pitch, int(me.swimming) | int(me.lamp) << 1 | int(me.glow_bait) << 2, me.line, me.bobber, me.hook, me.tension)


@rpc("any_peer", "unreliable_ordered")
func _player_state(at: Vector3, yaw: float, pitch: float, flags: int, line: int, bobber: Vector3, hook: Vector3, tension: float) -> void:
	var p: Player = players.get(multiplayer.get_remote_sender_id())
	if p == null or p.local or not at.is_finite() or not hook.is_finite() or not bobber.is_finite():
		return
	p.net_position = at
	p.yaw = yaw
	p.pitch = pitch
	p.swimming = flags & 1
	p.lamp = flags & 2
	p.glow_bait = flags & 4
	p.line = clampi(line, 0, 3) as Player.Line
	p.bobber = bobber
	p.hook = hook
	p.tension = tension
	p.last_heard = Time.get_ticks_msec()


@rpc("any_peer", "reliable")
func _ask_for_world() -> void:
	if multiplayer.is_server() and Net.active:
		var peer := multiplayer.get_remote_sender_id()
		shoal.send_all_to(peer)
		beds.send_all_to(peer)
