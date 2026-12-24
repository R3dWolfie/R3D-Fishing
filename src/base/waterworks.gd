class_name Waterworks
extends Node3D
## Water moves in whole can fills. Each machine saves its unfinished fill too.

const CAPACITY := {"barrel": 20, "water_tank": 80, "sun_still": 8, "kettle_still": 12, "water_filter": 16}
const MACHINES := ["sun_still", "kettle_still", "water_filter"]
const STORES := ["barrel", "water_tank"]
const BRINE := 16
const WOOD := 3
const SALT := 12
const CARTRIDGE := 48.0
const FILTER_DRAW := 4.0
const REFILL := {"sand": 2, "charcoal": 1, "fibre": 2}
const USE_REACH := 4.6
const INTAKE := 3.6

var base: Base
var _units: Array[Base.Piece] = []
var _routes: Dictionary = {}
var _hoses: Dictionary = {}
var _dirty := true
var _refresh_queued := false
var _serial := 0
var _pending := 0
var _paid: Dictionary = {}
var _sequence: Dictionary = {}


func _ready() -> void:
	base = get_parent()
	Net.left.connect(func(peer: int, _who: String) -> void: _sequence.erase(peer))


func clear() -> void:
	_units.clear()
	_routes.clear()
	_sequence.clear()
	for pair: Array in _hoses.values():
		pair[1].queue_free()
	_hoses.clear()
	if not _paid.is_empty():
		Save.give(_paid)
		_paid.clear()
	_pending = 0
	invalidate()


func invalidate() -> void:
	_dirty = true
	refresh_hoses()


func refresh_hoses() -> void:
	if not _refresh_queued and not Net.dedicated and DisplayServer.get_name() != "headless":
		_refresh_queued = true
		_refresh.call_deferred()


func _refresh() -> void:
	_refresh_queued = false
	if _dirty:
		_rebuild()
	if not Net.dedicated and DisplayServer.get_name() != "headless":
		_show_hoses()


static func _bucket(at: Vector3) -> Vector3i:
	return Vector3i((at / Base.SPRINKLER_PIPE).floor())


func _rebuild() -> void:
	_dirty = false
	_units.clear()
	_routes.clear()
	var buckets := {}
	var ends: Array[Base.Piece] = []
	for p: Base.Piece in base.pieces.values():
		if CAPACITY.has(p.kind):
			_units.append(p)
			buckets.get_or_add(_bucket(p.pos), []).append(p)
		if p.kind in MACHINES or p.kind in ["sprinkler", "garden_pump", GrowShelf.KIND]:
			ends.append(p)
	for p in ends:
		var near: Array[Base.Piece] = []
		var cell := _bucket(p.pos)
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					for other: Base.Piece in buckets.get(cell + Vector3i(x, y, z), []):
						if p == other or p.pos.distance_squared_to(other.pos) > Base.SPRINKLER_PIPE ** 2:
							continue
						if p.kind not in MACHINES or other.kind in STORES:
							near.append(other)
		near.sort_custom(func(a: Base.Piece, b: Base.Piece) -> bool:
			var da := p.pos.distance_squared_to(a.pos)
			var db := p.pos.distance_squared_to(b.pos)
			return a.id < b.id if da == db else da < db)
		_routes[p.id] = near
	for id: int in _hoses.keys():
		if not _routes.has(id):
			_hoses[id][1].queue_free()
			_hoses.erase(id)


static func fills(p: Base.Piece) -> int:
	return int(p.data.get("water", 0))


static func room(p: Base.Piece) -> int:
	return maxi(0, int(CAPACITY[p.kind]) - fills(p))


static func sea_intake(world: World, at: Vector3) -> bool:
	return at.y <= INTAKE and world.terrain.height(at.x, at.z) < -0.42 and not world.sheltered(at + Vector3.UP * 0.45)


func step(seconds: float, at: float, publish: bool) -> void:
	if _dirty:
		_rebuild()
	var rain := Weather.intensity(at)
	var sun := maxf(0.0, Clock.sun(at))
	var growth := Rules.much("growth")
	var changed := {}
	for p in _units:
		var before := _visible(p)
		if p.kind == "barrel":
			if rain > 0.0 and room(p) > 0 and base.world.weather.exposed(p.pos + Vector3.UP * 0.99):
				_make(p, 0.255 * seconds * rain, [], changed)
		elif p.kind in MACHINES:
			_run_machine(p, seconds, growth, sun, rain, changed)
		if _visible(p) != before:
			changed[p.id] = p
	if publish:
		for p: Base.Piece in changed.values():
			base._tell(p)


func level_changed(p: Base.Piece, before: int) -> void:
	var after := fills(p)
	var capacity: int = CAPACITY[p.kind]
	if (before > 0) != (after > 0) or (before >= capacity) != (after >= capacity):
		refresh_hoses()


func sprinkler_sources(p: Base.Piece) -> Array[Base.Piece]:
	if _dirty:
		_rebuild()
	return _routes[p.id] if _routes.has(p.id) else []


static func _visible(p: Base.Piece) -> Vector4i:
	var d := p.data
	return Vector4i(
		fills(p), ceili(d.get("brine", 0.0)),
		int(d.get("wood", 0)) + 8 * ceili(d.get("charge", 0.0)) + 512 * int(d.get("salt", 0)),
		ceili(d.get("media", 0.0) * 0.25) + (32 if d.get("working", false) else 0) + (64 if d.get("catching", false) else 0))


func _run_machine(p: Base.Piece, seconds: float, growth: float, sun: float, rain: float, changed: Dictionary) -> void:
	var targets: Array = _routes.get(p.id, [])
	var d := p.data
	var space := room(p)
	for tank: Base.Piece in targets:
		var moved := mini(fills(p), room(tank))
		if moved > 0:
			tank.data["water"] = fills(tank) + moved
			d["water"] = fills(p) - moved
			changed[tank.id] = tank
		space += room(tank) + moved
	var work := seconds * growth
	var available := maxf(0.0, space - d.get("fresh_work", 0.0))
	var output := 0.0
	var catching := false
	match p.kind:
		"sun_still":
			if available > 0.0 and (sun > 0.0 or rain > 0.0) and base.world.weather.exposed(p.pos + Vector3.UP * 0.68):
				output = minf(available, minf(d.get("brine", 0.0), work * 0.145 * sun * (1.0 - rain * 0.8)))
				d["brine"] = maxf(0.0, d.get("brine", 0.0) - output)
				_leave_salt(d, output)
				var caught := minf(available - output, seconds * rain * 0.06)
				catching = caught > 0.0
				d["working"] = output > 0.0
				output += caught
			else:
				d["working"] = false
		"kettle_still":
			output = _boil(d, minf(available, work * 0.5))
			d["working"] = output > 0.0
		"water_filter":
			var possible := minf(available, minf(d.get("media", 0.0), work * 0.82))
			if possible > 0.0 and sea_intake(base.world, p.pos):
				var bill := FILTER_DRAW * possible / (growth * 0.82)
				output = possible * Power.take(p.id, bill) / bill
				d["media"] = maxf(0.0, d.get("media", 0.0) - output)
			d["working"] = output > 0.0
	if p.kind == "sun_still":
		d["catching"] = catching
	if output > 0.0:
		_make(p, output, targets, changed)


static func _boil(d: Dictionary, possible: float) -> float:
	var brine: float = d.get("brine", 0.0)
	var charge: float = d.get("charge", 0.0)
	var n := minf(possible, brine)
	if n <= 0.0:
		return 0.0
	var wood: int = d.get("wood", 0)
	if n > charge and wood > 0:
		var burn := mini(wood, ceili((n - charge) / 12.0))
		charge += burn * 12.0
		d["wood"] = wood - burn
	n = minf(n, charge)
	d["charge"] = charge - n
	d["brine"] = brine - n
	_leave_salt(d, n)
	return n


## Every eight fills of sea water that turn into fresh leave one sea salt behind.
static func _leave_salt(d: Dictionary, n: float) -> void:
	var salt_work: float = d.get("salt_work", 0.0) + n / 8.0
	d["salt"] = mini(SALT, int(d.get("salt", 0)) + floori(salt_work))
	d["salt_work"] = fposmod(salt_work, 1.0)


static func _make(p: Base.Piece, amount: float, targets: Array, changed: Dictionary) -> void:
	var work: float = p.data.get("fresh_work", 0.0) + amount
	var n := floori(work + 0.000001)
	p.data["fresh_work"] = maxf(0.0, work - n)
	for tank: Base.Piece in targets:
		if n == 0:
			break
		var moved := mini(n, room(tank))
		if moved > 0:
			tank.data["water"] = fills(tank) + moved
			changed[tank.id] = tank
			n -= moved
	if n > 0:
		p.data["water"] = fills(p) + mini(n, room(p))


func _show_hoses() -> void:
	for id: int in _routes:
		var p: Base.Piece = base.pieces.get(id)
		if p == null:
			continue
		var next := _hose_end(p, _routes[id])
		var old: Array = _hoses.get(id, [0, null])
		var to := next.id if next != null else 0
		if old[0] == to:
			continue
		if is_instance_valid(old[1]):
			old[1].queue_free()
			_hoses.erase(id)
		if next != null:
			_hoses[id] = [to, WaterLooks.hose(base, p, next)]


static func _hose_end(p: Base.Piece, near: Array) -> Base.Piece:
	for other: Base.Piece in near:
		if (room(other) > 0 if p.kind in MACHINES else fills(other) > 0):
			return other
	return near[0] if not near.is_empty() else null


func can_use() -> bool:
	return _pending == 0


func ask(id: int, action: String, at := Vector3.ZERO, cost := {}) -> void:
	if _pending != 0 or (not cost.is_empty() and not Save.take(cost)):
		return
	_serial += 1
	_pending = _serial
	_paid = cost.duplicate()
	if rpc_id(1, &"_use", id, action, at, cost, _serial) != OK:
		_reply(_serial, "Could not reach the host", "", 0)


@rpc("any_peer", "reliable", "call_local")
func _use(id: int, action: String, at: Vector3, paid: Dictionary, order: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var who: Player = base.world.players.get(peer)
	if who == null or order <= int(_sequence.get(peer, 0)):
		return
	_sequence[peer] = order
	var p := base.piece_of(id, peer)
	var cost := {"wood": 1} if action == "fuel" else (REFILL if action == "refill" else {})
	var why := ""
	var gives := 0
	var effect := ""
	if not Power.paid_for(cost, paid, {}):
		why = "That needs different materials"
	elif who.frozen or who.asleep or base.power.limited(peer, "water use", 0.23):
		why = "Wait a moment"
	elif action in ["scoop", "spill"] and id == 0:
		why = _use_open_water(who, action, at)
		if why.is_empty():
			effect = "splash"
	elif action == "sip" and id == 0:
		if who.held != "can" or who.can_salt or who.can_water <= 0:
			why = "There's no fresh water in your can"
		else:
			who.can_water -= 1
			effect = "drink"
	elif p == null or not CAPACITY.has(p.kind):
		why = "There's no water piece here"
	elif who.eye().distance_squared_to(p.pos + Vector3.UP * 0.65) > USE_REACH ** 2:
		why = "Move closer"
	elif not _can_reach(who, p):
		why = "Something is in the way"
	else:
		match action:
			"draw":
				why = _draw(who, p)
				effect = "pour"
			"sip":
				if fills(p) <= 0:
					why = "There's no fresh water yet"
				else:
					p.data["water"] = fills(p) - 1
					effect = "drink"
			"brine":
				why = _pour_salt(who, p)
				effect = "pour"
			"fuel":
				if p.kind != "kettle_still" or p.data.get("wood", 0) >= WOOD:
					why = "There's no room for more wood"
				else:
					p.data["wood"] = int(p.data.get("wood", 0)) + 1
			"refill":
				if p.kind != "water_filter" or p.data.get("media", 0.0) > 0.01:
					why = "The filling can still be used"
				else:
					p.data["media"] = CARTRIDGE
			"salt":
				gives = int(p.data.get("salt", 0))
				if gives <= 0:
					why = "There's no salt to take"
				else:
					p.data["salt"] = 0
			_:
				why = "That doesn't work here"
		if why.is_empty():
			base._tell(p)
	if why.is_empty():
		_can.rpc_id(peer, who.can_water, who.can_salt)
		if effect == "splash":
			_splash.rpc(at)
	_reply.rpc_id(peer, order, why, effect, gives)


static func _draw(who: Player, p: Base.Piece) -> String:
	if who.can_salt and who.can_water > 0:
		return "Empty the salt water first"
	var n := mini(who.can_room() - who.can_water, fills(p))
	if n <= 0:
		return "Your can is full" if who.can_water >= who.can_room() else "There's no fresh water yet"
	who.can_water += n
	who.can_salt = false
	p.data["water"] = fills(p) - n
	return ""


static func _pour_salt(who: Player, p: Base.Piece) -> String:
	if p.kind not in ["sun_still", "kettle_still"]:
		return "This only holds fresh water"
	if not who.can_salt or who.can_water <= 0:
		return "Fill the can with sea water first"
	var before: float = p.data.get("brine", 0.0)
	var n := mini(who.can_water, floori(BRINE - before))
	if n <= 0:
		return "The basin is full"
	p.data["brine"] = before + n
	who.can_water -= n
	who.can_salt = who.can_water > 0
	return ""


func _use_open_water(who: Player, action: String, at: Vector3) -> String:
	var eye := who.eye()
	if not at.is_finite() or who.held != "can" or at.distance_squared_to(eye) > USE_REACH ** 2:
		return "Hold the can and move closer"
	var hit := _solid_hit(who, at)
	if not hit.is_empty() and at.distance_to(hit.position) > 0.23:
		return "Something is in the way"
	if action == "scoop":
		if not base.is_wet(at - Vector3.UP * 0.15) or base.world.is_rock(at - Vector3.UP * 0.08):
			return "Aim at the water"
		if who.can_water > 0 and not who.can_salt:
			return "Empty the fresh water first"
		if who.can_water >= who.can_room():
			return "Your can is full"
		who.can_water = who.can_room()
		who.can_salt = true
	else:
		if who.can_water <= 0:
			return "Your can is empty"
		who.can_water = 0
		who.can_salt = false
	return ""


func water_plant(who: Player, p: Base.Piece) -> bool:
	if not Garden.bed(p.kind) or who.frozen or who.asleep or who.eye().distance_squared_to(p.pos + Vector3.UP * 0.35) > USE_REACH ** 2:
		return false
	if who.can_water <= 0 or who.can_salt or base.power.limited(who.id, "water use", 0.23):
		return false
	who.can_water -= 1
	_can.rpc_id(who.id, who.can_water, false)
	return true


static func _can_reach(who: Player, p: Base.Piece) -> bool:
	var hit := _solid_hit(who, p.pos + Vector3.UP * 0.65)
	return hit.is_empty() or hit.collider.get_meta("piece", 0) == p.id


static func _solid_hit(who: Player, end: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(who.eye(), end, World.SOLID)
	query.exclude = [who.get_rid()]
	return who.get_world_3d().direct_space_state.intersect_ray(query)


static func aim(who: Player) -> Vector4:
	var eye := who.eye()
	var end := eye + who.look_basis() * Vector3.FORWARD * Hands.ARM
	var hit := _solid_hit(who, end)
	var stop: Vector3 = hit.get("position", end)
	var base_world := who.world.base
	for i in range(1, 21):
		var at := eye.lerp(stop, float(i) / 20.0)
		if base_world.is_wet(at) and not who.world.is_rock(at):
			return Vector4(at.x, at.y, at.z, 1.0)
	return Vector4(stop.x, stop.y, stop.z, 0.0)


@rpc("authority", "reliable", "call_local")
func _can(n: int, salty: bool) -> void:
	var who := base.world.me
	if who != null:
		who.can_water = clampi(n, 0, who.can_room())
		who.can_salt = n > 0 and salty


@rpc("authority", "reliable", "call_local")
func _reply(order: int, why: String, effect: String, salt: int) -> void:
	if order != _pending:
		return
	_pending = 0
	if why:
		if not _paid.is_empty():
			Save.give(_paid)
		base.said.emit(why)
	else:
		if effect:
			base.world.me.swing()
			if effect == "pour":
				Sfx.play("pour", -6.0)
			elif effect == "drink":
				Save.drink = minf(100.0, Save.drink + 18.0)
				Save.touch()
				Sfx.play("sip", -7.0, randf_range(0.94, 1.08))
		if salt > 0:
			Save.give({"sea_salt": salt})
	_paid.clear()


@rpc("authority", "unreliable", "call_local")
func _splash(at: Vector3) -> void:
	if not Net.dedicated:
		Sfx.play_at("splash", at, -14.0, 1.25, 16.0)
		WaterLooks.splash(self, at, 1.0)
