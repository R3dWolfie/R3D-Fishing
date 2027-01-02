class_name Fields
extends Node3D
## The fields of a world: the tractor in its shed, what it does, what the market boat pays for a load, and the
## table where farm boxes are packed (FarmBoxes). Where the tractor goes and who sits on it is the yard's business.

const ASK_FRAMES := 8
const REACH := 4.6
const WHATS := ["tool", "horn", "sell"]
const SEEN := 60.0

var world: World
var boxes := FarmBoxes.new()
var _asked := {}                     # host: peer -> physics frame of their last request
var _honked := {}
var _work_left := 0.0
var _mind_left := 0.0
var _pop := 0
var _rested := 0.0                   # seconds the tractor has stood still
var _cleared := -1


func _init() -> void:
	name = "Fields"


func _ready() -> void:
	FieldRow.land = world.terrain
	boxes.world = world
	add_child(boxes)
	Net.left.connect(func(peer: int, _who: String) -> void:
		_asked.erase(peer)
		_honked.erase(peer))


func reset() -> void:
	_asked.clear()
	_honked.clear()
	boxes.reset()


func rows() -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(FieldData.ROW, [])


func sheds() -> Array:
	world.neighbours.rooms.index()
	return world.neighbours.rooms.kinds.get(FieldData.SHED, [])


func tractors() -> Array:
	return world.shipyard.ships.values().filter(func(s: Ship) -> bool: return s is Tractor)


func tractor() -> Tractor:
	for ship: Ship in world.shipyard.ships.values():
		if ship is Tractor:
			return ship
	return null


## Why the hammer can't put one there, or "".
func why_not(kind: String, pos: Vector3, yaw: float) -> String:
	match kind:
		FieldData.ROW: return FieldRow.why_not(world.base, pos)
		FieldData.SHED: return TractorShed.why_not(world.base, pos, yaw)
		FieldData.TABLE: return "You have one already. Everybody orders at the same table" if boxes.table() != null else ""
	return ""


func furnish(p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	match p.kind:
		FieldData.ROW: FieldRow.furnish(world.base, p, root, body)
		FieldData.SHED: TractorShed.furnish(world.base, p, root, body)
		FieldData.TABLE: BoxView.furnish(world.base, p, root, body)


static func why_keep(world_: World, p: Base.Piece) -> String:
	if p.kind == FieldData.TABLE:
		return FarmBoxes.why_keep(p)
	if p.kind == FieldData.SHED:
		var t: Ship = world_.shipyard.moored(p.id)
		return "Somebody sits on the tractor" if t != null and t.occupied() else ""
	return ""


# ------------------------------------------------------------------ on the host

func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	_work_left -= delta
	if _work_left <= 0.0:
		_work_left = FieldWork.EVERY
		var t := tractor()
		var did := FieldWork.work(t) if t != null else []
		if not did.is_empty():
			_did.rpc(t.id, t.tool, did)
	_mind_left -= delta
	if _mind_left <= 0.0:
		_mind_left = 0.5
		_mind_the_shed()
		_mind_the_parked()
		_clear_the_ground()
		boxes.tick(0.5)


## People plan their way round one that stands still. One that drives they step aside for (Tractor.out_of_way).
func _mind_the_parked() -> void:
	var now: Array = []
	for t: Tractor in tractors():
		_rested = _rested + 0.5 if t.motion.length_squared() < 0.02 and t.berth in [Ship.Berth.FREE, Ship.Berth.HELD] else 0.0
		if _rested > 3.0:
			now = [[t.global_transform, -Tractor.NOSE, 1.3], [t.cart, -1.3, 1.25]]
	var walk := world.neighbours.walk
	var same: bool = now.size() == walk.parked.size() and range(now.size()).all(func(i: int) -> bool: return (now[i][0] as Transform3D).origin.distance_to(walk.parked[i][0].origin) < 0.25)
	if not same:
		walk.parked = now
		world.neighbours.layout_changed()


## The first shed comes with a tractor in it. One that stands about without a shed moves into a new one.
func _mind_the_shed() -> void:
	var yard := world.shipyard
	var t := tractor()
	if t != null and t.dock > 0 and yard.dock_piece(t.dock) == null:
		yard._release(t)
	if t != null and t.home > 0 and yard.dock_piece(t.home) == null:
		yard.homes.erase(t.home)
		t.home = 0
		yard._publish(t)
	for shed: Base.Piece in sheds():
		if yard.home_ship(shed.id) != null:
			continue
		if t == null:
			if yard.ships.size() >= Shipyard.MAX_SHIPS:
				return
			t = yard._new_ship(yard._next_id, TractorShed.held_at(shed), yard._yaw_of(shed), Ship.TRACTOR)
			t.jar = 0.5
			t.home = shed.id
			yard.homes[shed.id] = t
			yard._hold(t, shed)
		elif t.home == 0:
			t.home = shed.id
			yard.homes[shed.id] = t
			yard._publish(t)
		return


## Flowers and stones that lay where somebody ploughs are gone for as long as there's a field.
func _clear_the_ground() -> void:
	var list := rows()
	var now := hash(list.map(func(p: Base.Piece) -> int: return p.id))
	if now == _cleared:
		return
	_cleared = now
	var h := world.harvest
	for i in h.spots.size() if not list.is_empty() else 0:
		if h.is_there(i) and String(Harvest.KINDS[h.kinds[i]].tool).is_empty() and list.any(func(p: Base.Piece) -> bool: return FieldRow.inside(p, h.spots[i], 0.15)):
			h.away[i] = 60.0
			h._set_there.rpc(i, false)


## After a night slept through: the tractor in its shed has charged as far as the jars go, and its barrel is full.
func fast_forward(seconds: float) -> void:
	var t := tractor()
	if t == null or t.berth != Ship.Berth.HELD:
		return
	t.water = 1.0
	var grid: Power.Grid = world.base.power._grid_of.get(t.dock)
	if grid != null and grid.open:
		t.jar = minf(1.0, t.jar + absf(world.base.power._store(grid, -minf(seconds * FieldData.DRAW, (1.0 - t.jar) * Tractor.FULL))) / Tractor.FULL)
	world.shipyard._publish(t)


func ask(what: String, id: int, data := 0) -> void:
	_ask.rpc_id(1, what, id, data)


@rpc("any_peer", "reliable", "call_local")
func _ask(what: String, id: int, data: int) -> void:
	if not multiplayer.is_server() or not Net.active or not what in WHATS:
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var frame := Engine.get_physics_frames()
	if who == null or who.frozen or who.asleep or what != "horn" and frame < int(_asked.get(peer, -100)) + ASK_FRAMES:
		return
	if what == "horn":
		if frame < int(_honked.get(peer, -100)) + 40:
			return
		_honked[peer] = frame
	else:
		_asked[peer] = frame
	var why := _do(peer, who, what, id, data)
	if not why.is_empty():
		_say.rpc_id(peer, why)


func _do(peer: int, who: Player, what: String, id: int, data: int) -> String:
	if what == "sell":
		return _sell(peer, who, id)
	var t := world.shipyard.ships.get(id) as Tractor
	if t == null or t.crew[0] != peer:
		return ""
	if what == "horn":
		_toot.rpc(id)
	else:
		t.tool = posmod(t.tool + (1 if data >= 0 else -1), Tractor.TOOLS.size())
		t.busy = 0.0
		world.shipyard._publish(t)
	return ""


## The load goes to the market boat, as much of it as they want today.
func _sell(peer: int, who: Player, id: int) -> String:
	var shed: Base.Piece = world.base.pieces.get(id)
	if shed == null or shed.kind != FieldData.SHED or not Shipyard.near(who, shed.pos + Vector3.UP, REACH):
		return "Come closer to the shed"
	var t := world.shipyard.moored(id) as Tractor
	if t == null:
		return "Bring the trailer into the shed first"
	var list := TractorShed.load_of(shed, t.items)
	if list.is_empty():
		return "They want nothing of that today" if not t.items.is_empty() else "The trailer is empty"
	var sold := TractorShed.sold_today(shed)
	for item: String in list:
		t.items[item] = int(t.items[item]) - int(list[item])
		if t.items[item] <= 0:
			t.items.erase(item)
		sold[item] = int(sold.get(item, 0)) + int(list[item])
	shed.data["sold"] = sold
	world.base._tell(shed)
	world.shipyard._publish(t)
	_coins.rpc_id(peer, TractorShed.worth(list), "for %d off the trailer" % TractorShed.count(list))
	return ""


# ------------------------------------------------------------------ what everybody hears

@rpc("authority", "reliable", "call_local")
func _say(words: String) -> void:
	world.base.said.emit(words)


@rpc("authority", "reliable", "call_local")
func _coins(amount: int, what: String) -> void:
	if amount <= 0 or amount > 100000:
		return
	Save.money += amount
	Save.touch()
	Sfx.play("coin", -4.0)
	world.base.said.emit("$%d %s" % [amount, what])


@rpc("authority", "unreliable", "call_local")
func _toot(id: int) -> void:
	var t: Ship = world.shipyard.ships.get(id)
	if t != null:
		Sfx.play_at("tractor_horn", t.global_position + Vector3.UP, -10.0, randf_range(0.97, 1.03), 50.0)


## Earth flies, leaves rustle, and something small goes into the trailer.
@rpc("authority", "unreliable", "call_local")
func _did(id: int, tool: int, list: Array) -> void:
	var t := world.shipyard.ships.get(id) as Tractor
	if t == null:
		return
	t.busy = Time.get_ticks_msec() * 0.001 + 0.45
	if Net.dedicated or world.me == null or world.me.eye().distance_to(t.global_position) > SEEN:
		return
	for row: Variant in list.slice(0, 8):
		var p: Base.Piece = world.base.pieces.get(row[0]) if row is Array and row.size() == 2 else null
		if p == null or p.kind != FieldData.ROW:
			continue
		var at := FieldRow.at(p, clampi(int(row[1]), 0, Garden.PLACES - 1)) + Vector3.UP * 0.08
		_pop += 1
		match tool:
			Tractor.PLOUGH:
				world.harvest.chips(at, Color("7d5a43"), 5)
				Sfx.play_at("field_turn", at, -15.0, randf_range(0.9, 1.1), 20.0)
			Tractor.SOW:
				Sfx.play_at("field_seed", at, -17.0, 0.92 + 0.05 * (_pop % 5), 18.0)
				world.harvest.chips(at, Color("8a6446"), 2)
			Tractor.PICK:
				Sfx.play_at("field_pick", at, -13.0, 0.95 + 0.06 * (_pop % 4), 22.0)
				world.harvest.chips(at + Vector3.UP * 0.2, Color("8db45a"), 4)


func _process(delta: float) -> void:
	if not Net.active or Net.dedicated or world.me == null:
		return
	boxes.view(delta)
	var eye := world.me.eye()
	var ts := tractors()
	for p: Base.Piece in rows():
		if p.node == null or p.pos.distance_squared_to(eye) > 45.0 ** 2:
			continue
		var near: Array = ts.filter(func(t: Tractor) -> bool: return t.global_position.distance_squared_to(p.pos) < 49.0)
		if near.is_empty() and not p.parts.get("field_bent", false):
			continue
		p.parts["field_bent"] = not near.is_empty() or p.parts.get("field_low", {}).values().any(func(n: float) -> bool: return n < 1.0)
		FieldRow.bend(p, func(at: Vector3) -> float: return _pressed(near, at), delta)
	for shed: Base.Piece in sheds():
		if shed.node == null or not shed.parts.has("vane") or shed.pos.distance_squared_to(eye) > 90.0 ** 2:
			continue
		var air := world.wind_at(shed.pos + Vector3.UP * 3.0)
		var vane: Node3D = shed.parts.vane
		vane.rotation.y = lerp_angle(vane.rotation.y, atan2(air.x, air.y) - shed.yaw + 0.10 * sin(Clock.now * 1.9), 1.0 - exp(-1.6 * delta))
		var t := world.shipyard.moored(shed.id)
		var dusk := 1.0 - smoothstep(-0.08, 0.14, Clock.sun())
		var lit: float = move_toward(float(shed.parts.get("lit", 0.0)), dusk * (1.0 if t == null or t.jar >= 0.99 else 0.85 + 0.15 * sin(Clock.now * 2.2)), delta * 1.5)
		shed.parts["lit"] = lit
		(shed.parts.bulb as MeshInstance3D).set_instance_shader_parameter("lit", lit * 0.8)
		(shed.parts.light as OmniLight3D).visible = lit > 0.02
		(shed.parts.light as OmniLight3D).light_energy = 1.1 * lit


## How far a plant here is pressed down: under the belly, the wheels and the trailer.
func _pressed(near: Array, at: Vector3) -> float:
	for t: Tractor in near:
		var here := t.global_transform.affine_inverse() * at
		if absf(here.x) < 0.95 and here.z > -1.75 and here.z < 1.2:
			return 0.30
		here = t.cart.affine_inverse() * at
		if absf(here.x) < 0.95 and absf(here.z) < 1.1:
			return 0.34
	return 1.0
