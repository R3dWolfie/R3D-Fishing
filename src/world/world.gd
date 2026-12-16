class_name World
extends Node3D
## The sea, everyone in it, what they've built, and the messages and save files
## that keep it all in step.

signal blacked_out(reason: String)
signal back_up()
signal zone_entered(zone: String)

const SEND_EVERY := 0.05
const SAVE_EVERY := 20.0
const SAVE_VERSION := 1

var terrain := Terrain.new()
var ocean := Ocean.new()
var scenery := Scenery.new()
var mood := Mood.new()
var clock := Clock.new()
var harvest := Harvest.new()
var base := Base.new()
var beds := BaitBeds.new()
var shoal := Shoal.new()
var lurker := Lurker.new()
var goal := Goal.new()
var players := {}               # peer id -> Player
var me: Player
var menu_camera := Camera3D.new()
var hosting := false
var zone := ""
var _send_left := 0.0
var _save_left := SAVE_EVERY
var _zone_left := 0.0
var _pack_left := 15.0
var _menu_t := 0.0


func _ready() -> void:
	for pair: Array in [["Terrain", terrain], ["Ocean", ocean], ["Scenery", scenery], ["Mood", mood], ["Clock", clock], ["Base", base], ["Harvest", harvest], ["BaitBeds", beds], ["Shoal", shoal], ["Lurker", lurker], ["Goal", goal]]:
		pair[1].name = pair[0]
	scenery.terrain = terrain
	for n: Node in [harvest, base, beds, shoal, lurker, goal]:
		n.set("world", self)
	for n: Node in [terrain, ocean, scenery, mood, clock, base, harvest, beds, shoal, lurker, goal]:
		add_child(n)
	menu_camera.fov = 60.0
	menu_camera.far = 1600.0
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
	base.woke_up.connect(func() -> void:
		if me != null:
			me.asleep = false)
	Net.started.connect(_on_started)
	Net.ended.connect(_on_ended)
	Net.roster_changed.connect(_sync_players)


func _on_started() -> void:
	hosting = multiplayer.is_server()
	zone = ""
	base.reset()
	harvest.reset()
	beds.reset()
	goal.reset()
	if hosting:
		lurker.reset()
		Clock.now = Clock.DAY * 0.08
		load_world()
		shoal.start()
	_sync_players()
	if not hosting:
		_ask_for_world.rpc_id(1)


func _on_ended(_reason: String) -> void:
	Save.store(false)
	if hosting:
		save_world()
	hosting = false
	for p: Player in players.values():
		p.queue_free()
	players.clear()
	me = null
	shoal.clear()
	base.reset()
	harvest.reset()
	beds.reset()
	goal.reset()
	Clock.now = Clock.DAY * 0.08
	menu_camera.make_current()


func _exit_tree() -> void:
	if hosting:
		save_world()


# Saving: the host keeps the world, every player keeps their own pack.

static func world_path(slot: int) -> String:
	return "%s_world%d.sav" % [Save.path.get_basename(), slot]


## {day} of a saved world, or {} if the slot is empty.
static func peek(slot: int) -> Dictionary:
	var f := FileAccess.open(world_path(slot), FileAccess.READ)
	if f == null:
		return {}
	var data: Variant = f.get_var()
	return {"day": int(data.now / Clock.DAY) + 1, "lens": data.goal.have.count(true)} if data is Dictionary else {}


func save_world() -> void:
	var path := world_path(Save.world_slot)
	var f := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Could not save the world: %s" % error_string(FileAccess.get_open_error()))
		return
	f.store_var({"version": SAVE_VERSION, "now": Clock.now, "pieces": base.save_state(), "gone": harvest.save_state(), "goal": goal.save_state()})
	f.close()
	if FileAccess.file_exists(path):
		DirAccess.rename_absolute(path, path + ".bak")
	DirAccess.rename_absolute(path + ".tmp", path)


func load_world() -> void:
	var path := world_path(Save.world_slot)
	for p: String in [path, path + ".bak"]:
		var f := FileAccess.open(p, FileAccess.READ)
		if f == null:
			continue
		var data: Variant = f.get_var()
		if data is Dictionary and data.get("version", 0) == SAVE_VERSION:
			Clock.now = data.now
			base.load_state(data.pieces)
			harvest.load_state(data.gone)
			goal.load_state(data.goal)
			return
		push_warning("%s can't be read" % p)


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
	for p: Base.Piece in base.pieces.values():
		if p.kind == "bed" and p.data.get("who", "") == Net.name_of(id):
			return p.pos + Basis(Vector3.UP, p.yaw) * Vector3(0, 0.9, 0)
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
	back_up.emit()


func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == menu_camera:
		_menu_t += delta * 0.06
		menu_camera.position = Vector3(24.0 + sin(_menu_t) * 4.0, 6.5, -62.0 + cos(_menu_t) * 4.0)
		menu_camera.look_at(Vector3(-4, 2.5, -30))
	mood.night_eyes = 0.35 if me != null and Save.buffs.has("eyes") else 0.0
	if cam != null:
		mood.apply(cam.global_position)
	if not Net.active:
		return
	if hosting:
		_save_left -= delta
		if _save_left <= 0.0:
			_save_left = SAVE_EVERY
			save_world()
	if me == null:
		return
	_pack_left -= delta
	if _pack_left <= 0.0:
		_pack_left = 15.0
		Save.store(false)
	_zone_left -= delta
	if _zone_left <= 0.0:
		_zone_left = 1.0
		var now := SeaMap.zone_at(me.global_position.x, me.global_position.z)
		if now != zone:
			zone = now
			zone_entered.emit(zone)
	_send_left -= delta
	if _send_left <= 0.0:
		_send_left = SEND_EVERY
		if multiplayer.get_peers().size() > 0:
			var flags := int(me.swimming) | int(me.lamp) << 1 | int(me.glow_bait) << 2 | int(me.swinging) << 3 | int(me.asleep) << 4 | Items.HOTBAR.find(me.held) << 8
			_player_state.rpc(me.global_position, me.yaw, me.pitch, flags, me.line, me.bobber, me.hook, me.tension)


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
	p.swinging = flags & 8
	p.asleep = flags & 16
	p.held = Items.HOTBAR[clampi(flags >> 8, 0, Items.HOTBAR.size() - 1)]
	p.line = clampi(line, 0, 3) as Player.Line
	p.bobber = bobber
	p.hook = hook
	p.tension = tension
	p.last_heard = Time.get_ticks_msec()


@rpc("any_peer", "reliable")
func _ask_for_world() -> void:
	if multiplayer.is_server() and Net.active:
		var peer := multiplayer.get_remote_sender_id()
		clock.send_to(peer)
		base.send_to(peer)
		harvest.send_to(peer)
		goal.send_to(peer)
		shoal.send_all_to(peer)
		beds.send_all_to(peer)
