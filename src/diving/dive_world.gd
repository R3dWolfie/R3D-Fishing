class_name DiveWorld
extends Node3D
## The host leases seats and handholds, and fixes the size and rate of every breath.

const CORALS := [Vector2(41, 44), Vector2(82, 46), Vector2(88, 53), Vector2(146, -14),
	Vector2(157, -17), Vector2(167, -12), Vector2(211, 48), Vector2(-112, -223), Vector2(43, -370)]
const CORAL_PERIOD := 12.0
const CORAL_REACH := 1.8
const WATCH_DISTANCE := 3.35
const LEASE := 0.5
const MAX_BOTTLE_SERIAL := 2000000000
var world: World
var sites := PackedVector3Array()
var stations: Dictionary = {}
var _bell_cells: Dictionary = {}
var rests: Dictionary = {}
var grips: Dictionary = {}
var _donations: Dictionary = {}
var _bottle_wait: Dictionary = {}
var _coral_next: Dictionary = {}
var _moves: Dictionary = {}
var _motors: Dictionary = {}
var _motion_at: Dictionary = {}
var _given_tools: Dictionary = {}
var _receipt := 0
var _pending := 0
var _lease_left := 0.0
var _glints: Array[MeshInstance3D] = []
var _glint_time := 0.0


func _ready() -> void:
	Net.left.connect(_peer_left)
	set_process(DisplayServer.get_name() != "headless")
	for xz: Vector2 in CORALS:
		var ground := world.terrain.height(xz.x, xz.y)
		if ground > -2.1:
			continue
		var at := Vector3(xz.x, ground, xz.y)
		sites.append(at + Vector3.UP * 1.15)
		if DisplayServer.get_name() != "headless":
			_coral_picture(at, sites.size() - 1)


func reset() -> void:
	rests.clear()
	grips.clear()
	_donations.clear()
	_bottle_wait.clear()
	_coral_next.clear()
	_moves.clear()
	_motors.clear()
	_motion_at.clear()
	_given_tools.clear()
	_pending = 0
	_receipt = 0
	_lease_left = 0.0


func clear_stations() -> void:
	stations.clear()
	_bell_cells.clear()


func add_station(p: Base.Piece) -> void:
	stations[p.id] = p
	if p.kind == "air_bell":
		_bell_cells.get_or_add(_pump_cell(p.pos), []).append(p)


func remove_station(p: Base.Piece) -> void:
	if not stations.erase(p.id) or p.kind != "air_bell":
		return
	var cell := _pump_cell(p.pos)
	var bells: Array = _bell_cells[cell]
	bells.erase(p)
	if bells.is_empty():
		_bell_cells.erase(cell)


func pump_needed(at: Vector3) -> bool:
	if _bell_cells.is_empty():
		return false
	var c := _pump_cell(at)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for bell: Base.Piece in _bell_cells.get(c + Vector2i(x, z), []):
				if at.distance_squared_to(bell.pos) <= 81.0 and air_left(bell) < DiveGear.BELL_AIR - 1.0:
					return true
	return false


func _peer_left(peer: int, _name: String) -> void:
	rests.erase(peer)
	grips.erase(peer)
	for held: int in grips.keys():
		if grips[held] == peer:
			grips.erase(held)
	_donations.erase(peer)
	_bottle_wait.erase(peer)
	_coral_next.erase(peer)
	_moves.erase(peer)
	_motors.erase(peer)
	_motion_at.erase(peer)
	_given_tools.erase(peer)


static func wet(p: Player) -> bool:
	var at := (p.global_position if p.local else p.net_position) + Vector3.UP * Player.EYE
	return p.world.base.is_wet(at) and p.world.shipyard.aboard(p.id) == null


static func room_for_air(p: Player) -> bool:
	return p.oxygen < Save.tank_seconds() - 0.75 if p.local else p.dive.needs_air


static func eye(p: Player) -> Vector3:
	return (p.global_position if p.local else p.net_position) + Vector3.UP * Player.EYE


func clear_between(a: Vector3, b: Vector3) -> bool:
	var mask := 1 if world.base.in_dug(a) and world.base.in_dug(b) else World.SOLID
	var ray := PhysicsRayQueryParameters3D.create(a, b, mask)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func near(p: Player, at: Vector3, reach: float, aim := -1.0, wall := true) -> bool:
	if p == null or p.frozen or p.asleep:
		return false
	var from := eye(p)
	var to := at - from
	if not to.is_finite() or to.length_squared() > reach * reach:
		return false
	if aim > -1.0 and to.length_squared() > 0.16 and to.normalized().dot(p.look_basis() * Vector3.FORWARD) < aim:
		return false
	return not wall or clear_between(from, at)


func target(p: Player, ring_only: bool) -> int:
	var best := 0
	var distance := WATCH_DISTANCE
	for q: Player in world.players.values():
		if q == p or q.frozen or ring_only and q.dive.ring == 0:
			continue
		var at := q.global_position + Vector3.UP * (0.92 if ring_only else 1.22)
		var d := p.eye().distance_to(at)
		if d < distance and near(p, at, WATCH_DISTANCE, 0.81):
			best = q.id
			distance = d
	return best


## A portable pack can bring its spring. Thereafter only host-approved winding adds turns.
func admit(peer: int, spring: float) -> void:
	if spring >= 0.0 and is_finite(spring) and not _motors.has(peer):
		_motors[peer] = [clampf(spring, 0.0, DiveGear.SPRING), 0]


func _add_turns(peer: int, amount: float) -> void:
	var p: Player = world.players.get(peer)
	if p == null:
		return
	if not p.local:
		if not _motors.has(peer):
			return
		var motor: Array = _motors[peer]
		motor[0] = minf(DiveGear.SPRING, float(motor[0]) + amount)
	_charge.rpc_id(peer, amount)


func ask(action: String, id: int) -> void:
	_request.rpc_id(1, action, id)


@rpc("any_peer", "reliable", "call_local")
func _request(action: String, id: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	if p == null or p.frozen or p.asleep or world.shipyard.aboard(peer) != null:
		return
	if action == "leave":
		rests.erase(peer)
		grips.erase(peer)
		return
	if action == "wind":
		var speed := p.velocity.length() if p.local else float(_motion_at.get(peer, [0, 0.0])[1])
		if p.held == "sea_scooter" and p.swimming and not p.dive.motor and speed < 3.15 and not world.base.power.limited(peer, "turn spring", 0.24):
			_add_turns(peer, 11.0)
		return
	if action == "stand":
		_wind_on_stand(peer, p, id)
		return
	if action == "rest":
		_seat(peer, p, id)
		return
	if action == "ring":
		_hold_ring(peer, p, id)


func _wind_on_stand(peer: int, p: Player, id: int) -> void:
	var stand: Base.Piece = stations.get(id)
	if stand == null or stand.kind != "scooter_stand" or p.held != "sea_scooter" or not near(p, stand.pos + Vector3.UP * 1.02, 3.9):
		return
	if not p.local and not _motors.has(peer):
		return
	var charged := float(Save.dive_gear.spring if p.local else _motors[peer][0])
	var space := DiveGear.SPRING - charged
	if space <= 0.05 or world.base.power.limited(peer, "wind scooter", 0.7):
		return
	var sparks := Power.take(id, clampf((space - 3.0) / 4.3, 0.0, 1.4))
	_add_turns(peer, 3.0 + sparks * 4.3)
	_stand_turn.rpc(id, Clock.now + 0.82)


func _seat(peer: int, p: Player, id: int) -> void:
	var bell: Base.Piece = stations.get(id)
	if bell == null or bell.kind != "air_bell" or not wet(p) or not near(p, bell.pos + Vector3(0, 1.25, -0.09), 3.1):
		return
	if rests.has(peer) or world.base.power.limited(peer, "air bell", 0.55):
		return
	var free := [true, true]
	for other: int in rests:
		var lease: Vector3i = rests[other]
		if lease.x == id:
			free[lease.y] = false
	var slot := free.find(true)
	if slot < 0:
		_note.rpc_id(peer, "Both places are taken")
		return
	var at := _seat_at(bell, slot)
	if not clear_between(eye(p), at + Vector3.UP * Player.EYE):
		return
	rests[peer] = Vector3i(id, slot, Time.get_ticks_msec() + 2300)
	grips.erase(peer)
	_rest.rpc_id(peer, id, at)


static func _seat_at(bell: Base.Piece, slot: int) -> Vector3:
	return bell.pos + Vector3(-0.44 if slot == 0 else 0.44, 0.29, -0.17).rotated(Vector3.UP, bell.yaw)


func _hold_ring(peer: int, p: Player, id: int) -> void:
	var friend: Player = world.players.get(id)
	if p.dive.ring != 0 or not world.base.is_wet(eye(p) - Vector3.UP * 0.95) or friend == null or friend == p or friend.dive.ring == 0 or grips.values().has(id):
		return
	if not near(p, eye(friend) - Vector3.UP * 0.4, WATCH_DISTANCE) or world.base.power.limited(peer, "ring grip", 0.6):
		return
	rests.erase(peer)
	grips[peer] = id
	_grip.rpc_id(peer, id)


@rpc("authority", "unreliable_ordered", "call_local")
func _stand_turn(id: int, until: float) -> void:
	var stand: Base.Piece = stations.get(id)
	if stand != null and stand.parts.has("dial"):
		stand.parts.dial.set_instance_shader_parameter("turning_until", until)


@rpc("authority", "reliable", "call_local")
func _charge(amount: float) -> void:
	if world.me != null and Save.tools.has("sea_scooter"):
		world.me.dive.charge(clampf(amount, 0.0, 11.0))


@rpc("authority", "reliable", "call_local")
func _rest(id: int, at: Vector3) -> void:
	if world.me != null and not world.me.frozen and world.shipyard.aboard(world.me.id) == null:
		world.me.dive.rest(id, at)


@rpc("authority", "reliable", "call_local")
func _grip(peer: int) -> void:
	if world.me != null and (peer == 0 or world.me.swimming or world.me.dive.at_surface()) and world.shipyard.aboard(world.me.id) == null:
		world.me.dive.friend_ring = peer


@rpc("authority", "reliable", "call_local")
func _note(words: String) -> void:
	if world.me != null:
		world.me.angler.message.emit(words)


func bottle(id: int) -> void:
	var p := world.me
	if p == null or not wet(p):
		_note("Use the bottle under water")
		return
	if id == 0:
		if p.oxygen < Save.tank_seconds() - 1.0 and Save.take({"air_bottle": 1}):
			p.dive.give_air(DiveGear.BOTTLE_AIR)
			Sfx.play("plop", -12.0, 1.25)
		return
	if _pending != 0 or Save.count("air_bottle") <= 0:
		return
	_receipt += 1
	_pending = _receipt
	if rpc_id(1, &"_offer", id, _pending) != OK:
		_pending = 0


@rpc("any_peer", "reliable", "call_local")
func _offer(id: int, serial: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	var to: Player = world.players.get(id)
	var now := Time.get_ticks_msec()
	var prior: Vector3i = _donations.get(peer, Vector3i.ZERO)
	if serial <= prior.x or serial > MAX_BOTTLE_SERIAL:
		return
	# Record refusals too. Retrying a receipt cannot make a second breath.
	_donations[peer] = Vector3i(serial, 0, 0)
	if peer != id and p != null and to != null and p.held == "item" and p.held_item == "air_bottle" and wet(p) and wet(to) and room_for_air(to) and near(p, eye(to) - Vector3.UP * 0.13, WATCH_DISTANCE) and now >= int(_bottle_wait.get(peer, 0)) and not world.base.power.limited(peer, "air bottle", 0.8):
		_donations[peer] = Vector3i(serial, id, now + 3600)
		_authorize.rpc_id(peer, serial)
	else:
		_bottle_result.rpc_id(peer, serial, false)


@rpc("authority", "reliable", "call_local")
func _authorize(serial: int) -> void:
	if _pending != serial:
		return
	_pending = 0
	if world.me == null or not wet(world.me) or not Save.take({"air_bottle": 1}):
		return
	_pending = -serial
	Save.dive_gear.bottle_held = true
	Save.touch()
	if rpc_id(1, &"_donate", serial) != OK and _pending == -serial:
		_bottle_result(serial, false)


@rpc("any_peer", "reliable", "call_local")
func _donate(serial: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var lease: Vector3i = _donations.get(peer, Vector3i.ZERO)
	if lease.x != serial or lease.y == 0:
		return
	_donations[peer] = Vector3i(serial, 0, 0)
	var from: Player = world.players.get(peer)
	var to: Player = world.players.get(lease.y)
	var now := Time.get_ticks_msec()
	var ok := now <= lease.z and from != null and to != null and wet(from) and wet(to) and room_for_air(to) and near(from, eye(to), WATCH_DISTANCE + 0.25) and now >= int(_bottle_wait.get(to.id, 0))
	if ok and to.local:
		_breath(DiveGear.BOTTLE_AIR)
	elif ok:
		ok = rpc_id(to.id, &"_breath", DiveGear.BOTTLE_AIR) == OK
	if ok:
		_bottle_wait[peer] = now + 2800
		_bottle_wait[to.id] = now + 1600
	_bottle_result.rpc_id(peer, serial, ok)


@rpc("authority", "reliable", "call_local")
func _bottle_result(serial: int, accepted: bool) -> void:
	if absi(_pending) != serial:
		return
	if _pending < 0:
		Save.dive_gear.bottle_held = false
		if not accepted:
			Save.give({"air_bottle": 1})
		Save.touch()
	_pending = 0
	_note("Shared a breath" if accepted else "Keep the bottle and swim closer")


@rpc("authority", "reliable", "call_local")
func _bell_breath(id: int, amount: float) -> void:
	if world.me != null and world.me.dive.bell == id:
		world.me.dive.resting_air_until = Clock.now + LEASE * 2.0
		_breath(amount)


@rpc("authority", "reliable", "call_local")
func _breath(amount: float) -> void:
	if world.me != null and not world.me.frozen and wet(world.me):
		world.me.dive.give_air(clampf(amount, 0.0, DiveGear.BOTTLE_AIR))


func return_bottle() -> void:
	if _pending < 0:
		Save.dive_gear.bottle_held = false
		Save.give({"air_bottle": 1})
	_pending = 0


func _physics_process(delta: float) -> void:
	if not Net.active:
		return
	_lease_left -= delta
	if _lease_left > 0.0:
		return
	_lease_left = LEASE
	if multiplayer.is_server():
		for peer: int in grips.keys():
			var holder: Player = world.players.get(peer)
			var ring: Player = world.players.get(grips[peer])
			if ring == null or holder == null or ring.dive.ring == 0 or not near(holder, eye(ring), 4.4):
				grips.erase(peer)
				if holder != null:
					_grip.rpc_id(peer, 0)
		for peer: int in rests.keys():
			var p: Player = world.players.get(peer)
			var seat: Vector3i = rests[peer]
			var bell: Base.Piece = stations.get(seat.x)
			if bell == null or not wet_or_null(p) or not near(p, _seat_at(bell, seat.y) + Vector3.UP * Player.EYE, 2.1):
				if Time.get_ticks_msec() > seat.z or bell == null:
					rests.erase(peer)
					if p != null:
						_rest.rpc_id(peer, 0, Vector3.ZERO)
				continue
			var air := air_left(bell)
			if air > 0.0 and room_for_air(p):
				var dose := minf(air, 6.0 * LEASE)
				bell.data["air"] = air - dose
				_bell_breath.rpc_id(peer, bell.id, dose)
		for p: Player in world.players.values():
			_coral_air(p)


static func wet_or_null(p: Player) -> bool:
	return p != null and wet(p)


func _coral_air(p: Player) -> void:
	if p.frozen or not wet(p) or not room_for_air(p) or Clock.now < float(_coral_next.get(p.id, -1.0)):
		return
	for i in sites.size():
		if eye(p).distance_squared_to(sites[i]) <= CORAL_REACH * CORAL_REACH and fposmod(Clock.now + i * 2.8, CORAL_PERIOD) < 3.3 and near(p, sites[i], CORAL_REACH):
			_coral_next[p.id] = Clock.now + CORAL_PERIOD - 0.5
			_breath.rpc_id(p.id, 8.0)
			return


static func air_left(p: Base.Piece) -> float:
	return DiveGear.number(p.data.get("air"), DiveGear.BELL_AIR, DiveGear.BELL_AIR)


func fill(seconds: float, powered := true) -> void:
	if _bell_cells.is_empty() or seconds <= 0.0:
		return
	var pumps := {}
	if powered:
		for id: int in world.base.power._farms:
			var device: Base.Piece = world.base.power.devices[id]
			if device.data.get("power_on", true) and float(world.base.power._rate.get(id, 0.0)) >= 0.5:
				pumps.get_or_add(_pump_cell(device.pos), []).append(device.pos)
	for p: Base.Piece in stations.values():
		if p.kind != "air_bell":
			continue
		var old := air_left(p)
		var rate := 0.65
		if powered and old < DiveGear.BELL_AIR - 0.35:
			if _near_pump(p.pos, pumps):
				rate += 0.95
			rate += Power.take(p.id, 2.5 * seconds) * 2.2 / seconds
		var now := minf(DiveGear.BELL_AIR, old + seconds * rate)
		p.data["air"] = now
		if absf(float(p.data.get("air_seen", DiveGear.BELL_AIR)) - now) >= 3.0 or now == DiveGear.BELL_AIR and p.data.get("air_seen", now) != now:
			p.data["air_seen"] = now
			world.base._tell(p)


static func _pump_cell(at: Vector3) -> Vector2i:
	return Vector2i(floori(at.x / 9.0), floori(at.z / 9.0))


static func _near_pump(at: Vector3, cells: Dictionary) -> bool:
	if cells.is_empty():
		return false
	var c := _pump_cell(at)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for pos: Vector3 in cells.get(c + Vector2i(x, z), []):
				if at.distance_squared_to(pos) <= 81.0:
					return true
	return false


func limit_bits(p: Player, bits: int, at: Vector3, held: int) -> int:
	bits &= DiveGear.ALL
	if not bits & DiveGear.BELT:
		bits &= ~DiveGear.FILLED
	if bits & DiveGear.MOTOR and (held != Items.HOTBAR.find("sea_scooter") or bits & DiveGear.FILLED or not world.base.is_wet(at + Vector3.UP * 0.4)):
		bits &= ~DiveGear.MOTOR
	var form := (bits & DiveGear.RING_BITS) >> DiveGear.RING_SHIFT
	if form and (form > DiveGear.SHAPES.size() or bits & DiveGear.FILLED or absf(world.base.water_level(at) - at.y - 1.0) > 0.9):
		bits &= ~DiveGear.RING_BITS
	if multiplayer.is_server():
		if not _motors.has(p.id) or float(_motors[p.id][0]) <= 0.0:
			bits &= ~DiveGear.MOTOR
		if not rests.has(p.id):
			bits &= ~DiveGear.REST
		if not grips.has(p.id):
			bits &= ~DiveGear.GRIP
	if world.shipyard.aboard(p.id) != null:
		bits &= ~(DiveGear.FILLED | DiveGear.MOTOR | DiveGear.RING_BITS | DiveGear.REST | DiveGear.GRIP)
	return bits


func observe_motion(p: Player, at: Vector3, bits: int) -> void:
	if not multiplayer.is_server() or not _motors.has(p.id):
		return
	var now := Time.get_ticks_msec()
	var before: Array = _motion_at.get_or_add(p.id, [now, 0.0])
	if now > int(before[0]):
		var elapsed := maxf(0.025, (now - int(before[0])) * 0.001)
		_motion_at[p.id] = [now, minf(24.0, at.distance_to(p.net_position) / elapsed)]
	var motor: Array = _motors[p.id]
	if bits & DiveGear.MOTOR:
		var began := int(motor[1])
		var seconds := clampf((now - began) * 0.001, 0.0, 0.31) if began > 0 else 0.05
		motor[0] = maxf(0.0, float(motor[0]) - seconds)
		motor[1] = now
	else:
		motor[1] = 0


func accept_motion(p: Player, at: Vector3, bits: int) -> bool:
	if not multiplayer.is_server():
		return true
	var now := Time.get_ticks_msec()
	var accelerating := bits & (DiveGear.MOTOR | DiveGear.FILLED | DiveGear.RING_BITS) != 0
	if not accelerating and not _moves.has(p.id):
		return true
	var last: Array = _moves.get(p.id, [p.net_position, now - 50, 1.8, now])
	var elapsed := clampf((now - int(last[1])) * 0.001, 0.0, 0.45)
	var max_speed := 12.2 if bits & DiveGear.MOTOR else (8.8 if bits & DiveGear.FILLED else (4.7 if bits & DiveGear.RING_BITS else 12.2))
	var len: float = at.distance_to(last[0])
	var credit := minf(2.2, float(last[2]) + max_speed * elapsed)
	if len > credit:
		# Recover from a spawn or an ordinary movement discontinuity after the gear stops.
		if accelerating or now - int(last[3]) < 1300:
			_moves[p.id] = [last[0], now, credit, last[3]]
			return false
		_moves.erase(p.id)
		return true
	if accelerating or now - int(last[3]) < 1300:
		_moves[p.id] = [at, now, credit - len, now if accelerating else last[3]]
	else:
		_moves.erase(p.id)
	return true


func _coral_picture(at: Vector3, i: int) -> Node3D:
	var node := Node3D.new()
	node.position = at
	add_child(node)
	var k := MeshKit.new()
	k.blob(Vector3.UP * 0.14, Vector3(0.72, 0.30, 0.55), Color("705f83"), 7, 14)
	for j in 7:
		var a := j * 2.4 + i
		var foot := Vector3(cos(a) * 0.28, 0.15, sin(a) * 0.28)
		var tip := foot * 1.7 + Vector3.UP * (0.32 + j * 0.083)
		k.rod(foot, tip, 0.14, 0.094, 9, DiveLooks.TEAL)
		k.blob(tip, Vector3(0.174, 0.116, 0.171), DiveLooks.CORAL.lightened(j * 0.035), 7, 12)
		k.blob(tip + Vector3.UP * 0.09, Vector3(0.088, 0.042, 0.088), MeshKit.glow(DiveLooks.TEAL, 0.52), 6, 10)
	var m := MeshInstance3D.new()
	m.mesh = k.commit()
	m.material_override = Scenery.material()
	Settings.draw_until(m, 100.0)
	node.add_child(m)
	var bubble := DiveLooks.bubbles(node, 2.0, 0.39)
	bubble.position.y = 0.76
	bubble.set_instance_shader_parameter("coral", true)
	bubble.set_instance_shader_parameter("offset", i * 2.8)
	Settings.draw_until(bubble, 64.0)
	return node


func _process(delta: float) -> void:
	_glint_time -= delta
	if _glint_time > 0.0:
		return
	_glint_time = 0.36
	var p := world.me
	if p == null or not p.under or not p.dive.worn & DiveGear.MASK:
		for m: MeshInstance3D in _glints:
			m.hide()
		return
	if _glints.is_empty():
		for i in 14:
			_glints.append(DiveView.glint(self, i))
	var points := world.harvest.diving_glints(p.eye(), 23.0)
	for record: Dictionary in world.finds.records.values():
		if record.kind in ["chest", "wash"]:
			var at := world.finds.position(record) + Vector3.UP * 0.16
			if at.distance_squared_to(p.eye()) < 529.0 and world.base.is_wet(at):
				points.append(at)
	var used := 0
	for at: Vector3 in points:
		_glints[used].global_position = at
		_glints[used].show()
		used += 1
		if used == _glints.size():
			return
	for i in range(used, _glints.size()):
		_glints[i].hide()


func take_tool(peer: int, p: Player, station: Base.Piece, item: String, requested: Variant) -> int:
	if requested is not int or requested < 1 or not world.base.power._near(peer, station, Hands.ARM + 0.8):
		return 0
	var given: Dictionary = _given_tools.get_or_add(peer, {})
	if given.has(item) or p.local and Save.tools.has(item):
		return 0
	given[item] = true
	return 1


func craft(recipe: int, times: int, station: int) -> String:
	var r: Dictionary = Items.RECIPES[recipe]
	var bench: Base.Piece = world.base.pieces.get(station)
	if bench == null or bench.kind != "workbench" or r.at != "workbench":
		return "Go to a workbench"
	if times != 1 and not (times == 5 and r.gives == "air_bottle"):
		return "Choose how many to make"
	var why := Base._recipe_lock(r.gives)
	if why:
		return why
	if Items.is_gear(r.gives) and Save.tools.has(r.gives):
		return "You already have one"
	var cost := _craft_cost(r, times)
	var pay := world.base.split_cost(cost, world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	if not Save.room_for({r.gives: times}):
		return "Your pack is full"
	return world.base.room_requests.send(world.base, station, "dive_craft",
		{"recipe": recipe, "times": times, "from": pay[1]}, pay[0])


static func _craft_cost(recipe: Dictionary, times: int) -> Dictionary:
	var cost := {}
	for item: String in recipe.cost:
		cost[item] = recipe.cost[item] * times
	return cost


func request_craft(peer: int, bench: Base.Piece, p: Player, data: Dictionary) -> void:
	var receipt: Variant = data.get("receipt")
	if receipt is not int or not world.base.room_requests.claim(peer, receipt):
		return
	var why := _make_gear(peer, bench, p, data)
	world.base._use_answer.rpc_id(peer, receipt, why)


func _make_gear(peer: int, bench: Base.Piece, p: Player, data: Dictionary) -> String:
	if bench == null or bench.kind != "workbench" or not near(p, bench.at() + Vector3.UP * 1.32, Hands.ARM + 0.7):
		return "Go to a workbench"
	if world.base.power.limited(peer, "make dive gear", 0.14):
		return "Give it a moment"
	var index: Variant = data.get("recipe")
	var times: Variant = data.get("times")
	if index is not int or index < 0 or index >= Items.RECIPES.size() or times is not int:
		return "Choose a recipe"
	var r: Dictionary = Items.RECIPES[index]
	if r not in DiveGear.RECIPES or r.at != "workbench" or (times != 1 and not (times == 5 and r.gives == "air_bottle")):
		return "Choose a recipe"
	var why := Base._recipe_lock(r.gives)
	if why:
		return why
	var paid: Variant = data.get("paid")
	var from: Variant = data.get("from")
	if paid is not Dictionary or from is not Dictionary or not Power.paid_for(_craft_cost(r, times), paid, from):
		return "Check the materials"
	if not world.base._pull(from, p.global_position):
		return "Someone else just used those materials"
	if DiveGear.TOOLS.has(r.gives):
		_given_tools.get_or_add(peer, {})[r.gives] = true
	if r.gives == "sea_scooter":
		admit(peer, DiveGear.SPRING)
	world.base._give.rpc_id(peer, {r.gives: times})
	return ""
