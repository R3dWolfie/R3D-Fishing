class_name Power
extends Node3D
## The host accounts in sparks. Rates are sparks per second.

const REACH := 7.5
const SEA_REACH := 15.0            # from the sea floor outside to a room
const WIRE_REACH := 16.0
const USE_REACH := 4.8
const END_REACH := 8.5
const MAX_WIRES := 400
const WIRES_PER_POST := 4
const STEP := 1.0
const CRANK_LEASE := 1.05
const GROUND := -1000            # stands in for a building: everything on the ground or sea floor

# A station's speed is its full-power multiplier. Other draws are accessories.
# Code-driven consumers use external = true and draw through take().
static var KINDS := {
	"hand_crank": {"make": 6.0, "port": 1.02},
	"sunflower_panel": {"make": 8.0, "port": 0.38},
	"sail_wheel": {"make": 9.0, "port": 0.44},
	"tide_wheel": {"make": 6.5, "port": 1.8},
	"turbine": {"make": 9.0, "port": 0.82},
	"spark_jar": {"store": 180.0, "port": 0.88},
	"spark_bank": {"store": 720.0, "port": 1.1},
	"wire_post": {"port": 1.95},
	"power_switch": {"control": true, "port": 0.86},
	"dusk_sensor": {"control": true, "port": 0.55},
	"shell_lamp": {"draw": 0.8, "light": true, "toggle": true},
	"petal_lamp": {"draw": 1.2, "light": true, "toggle": true},
	"string_lights": {"draw": 1.6, "light": true, "toggle": true},
	"garden_pump": {"draw": 2.5, "toggle": true},
	"sprinkler": {"draw": 1.0, "external": true},
	"water_filter": {"draw": Waterworks.FILTER_DRAW, "external": true, "port": 1.73},
	"music_box": {"draw": 0.6, "toggle": true},
	"aquarium": {"draw": 0.8, "light": true},
	"tank": {"draw": 0.5, "light": true},
	"kiln": {"draw": 3.0, "speed": 1.75},
	"sawbench": {"draw": 2.0, "speed": 2.0},
	"solder_bench": {"draw": 2.0, "speed": 1.5},
	"winder": {"draw": 2.0, "speed": 2.0},
	"printer": {"draw": 4.0, "speed": 2.0},
	"cnc": {"draw": 5.0, "speed": 2.0},
	"lathe": {"draw": 3.0, "speed": 1.75},
	"sewing": {"draw": 2.0, "speed": 1.5},
	"boathouse": {"draw": 4.0, "external": true},
	"walnut_pool": {"draw": 4.0, "external": true},
	"scooter_stand": {"draw": 2.0, "external": true, "port": 0.66},
	"air_bell": {"draw": 2.5, "external": true, "port": 0.24},
	"spark_mill": SparkMill.POWER,
	ElectricData.STOVE: ElectricData.POWER.electric_stove, ElectricData.FRYER: ElectricData.POWER.fryer,
	ElectricData.COFFEE: ElectricData.POWER.coffee_machine, ElectricData.IRON: ElectricData.POWER.waffle_iron,
	LivelyData.STATION: LivelyData.POWER.train_station, LivelyData.POPCORN: LivelyData.POWER.popcorn_cart, LivelyData.NEON: LivelyData.POWER.neon_sign,
	LivelyData.JUKEBOX: LivelyData.POWER.jukebox, LivelyData.WASHER: LivelyData.POWER.dishwasher, LivelyData.FRIDGE: LivelyData.POWER.big_fridge,
	FieldData.SHED: FieldData.POWER,
	FairData.WHEEL: FairData.POWER.ferris_wheel, FairData.HOOK: FairData.POWER.arcade_hook, FairData.CRABS: FairData.POWER.arcade_crabs,
	DeepData.KETTLE: DeepData.KETTLE_POWER,
	TidyData.CRAB: TidyData.POWER, TidyData.SNAIL: TidyData.POWER, TidyData.MOLE: TidyData.POWER,
	HazelDock.KIND: HazelDock.POWER,
	CocoDock.KIND: HazelDock.POWER,
	# A home on the sea floor: src/sea_power/.
	SeaPower.LEAF: SeaPower.KINDS.sun_leaf,
	SeaPower.CAP: SeaPower.KINDS.spring_cap,
	SeaPower.POT: SeaPower.KINDS.scrap_pot,
	SeaPower.GRANNY: SeaPower.KINDS.granny_jar,
	SeaPower.POCKET: SeaPower.KINDS.pocket_jar,
	SeaPower.DIAL: SeaPower.KINDS.home_dial,
	SeaPower.JELLY: SeaPower.KINDS.jelly_lamp,
	SeaPower.BASKET: SeaPower.KINDS.warm_basket,
	SeaPower.FISH: SeaPower.KINDS.bubble_fish,
	# A room under water carries sparks to everything in it and to the rooms beside it, and
	# its own light shines brighter on them. So a generator near the house is all it takes.
	"pod": SeaPower.ROOM,
	"big_dome": SeaPower.ROOM,
	"glass_tunnel": SeaPower.ROOM,
	GrowShelf.KIND: GrowShelf.POWER,
	PrintData.PRINTER: {"draw": 7.0, "rank": 2},      # by its level, see draw_of
	CableData.HOUSE: CableData.POWER,                 # only what is left over: IslandCable.sell
	ClawData.KIND: ClawData.POWER,
}
## When the jars run low the last of them is for lamps, air and warmth: machines and
## music only get what is made right now. SeaPower.rank says who is what.
const SAVE_AT := 0.15
const SAVE_TILL := 0.25

class Grid:
	var id := 0
	var members: Array[int] = []
	var sources: Array[int] = []
	var jars: Array[int] = []
	var sinks: Array[int] = []
	var controls: Array[int] = []
	var spare := 0.0
	var charge := 0.0
	var capacity := 0.0
	var made := 0.0
	var wanted := 0.0
	var outside := 0.0                # what code-driven consumers asked for since the last step
	var open := true
	var dark := true

var base: Base
var devices := {}
var wires := {}                   # Vector2i of endpoint IDs -> mesh index
var _grids := {}
var _grid_of := {}
var _islands := {}
var _routes: Array[Array] = []    # [from island, to island, wire], tips first
var _degree := {}
var _solar := {}
var _tide := {}
var _leaf := {}                   # sun leaf -> the share of the light that reaches it
var _warm := {}                   # spring cap -> what its spring gives
var _saving := {}                 # grid ID -> machines are resting for the lamps
var _farms := {}
var _wet_work := {}
var _cranks := {}                 # peer -> [piece, expiry]
var _last_action := {}
var _last_pulse := {}
var _spent := {}
var _rate := {}
var _speeds := {}
var _meters := {}                 # piece ID -> [tenths made, % served, % in jar, % work speed]
var _totals := {}                 # grid ID -> [tenths made, tenths wanted, charge, capacity]
var _flow := {}                   # wire -> % brightness
var _hung := {}                   # wire -> visual_time it was hung, for the spark that runs along it
var _balances := {}
var _last_made := {}
var _flow_dirty := false
var _batch: MultiMeshInstance3D
var _dirty := true
var _elapsed := 0.0
var _left := STEP
var visual_time := 0.0
var _effects_left := 0.0
var _step_seconds := STEP
var _sounds := {}
static var _active: Power


func _ready() -> void:
	base = get_parent()
	_batch = MultiMeshInstance3D.new()
	_batch.material_override = PowerLooks.cable_material()
	_batch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_batch.extra_cull_margin = 0.8
	add_child(_batch)
	PowerLooks.setup()


func clear() -> void:
	if _active == self:
		_active = null
	for map: Dictionary in [devices, wires, _grids, _grid_of, _islands, _degree, _solar, _tide, _leaf, _warm, _saving, _farms, _wet_work, _cranks, _last_action, _last_pulse, _spent, _rate, _speeds, _meters, _totals, _flow, _hung, _balances, _last_made, _sounds]:
		map.clear()
	_routes.clear()
	_flow_dirty = false
	_batch.multimesh = null
	_elapsed = 0.0
	_left = STEP
	_dirty = true


static func available() -> bool:
	return Net.active and (Net.multiplayer.is_server() or Net.remote_settings.get("power", false) == true)


static func paid_for(cost: Dictionary, paid: Dictionary, from: Dictionary) -> bool:
	if cost.has(Honey.PLAIN):
		paid = Honey.folded(paid)
		from = Honey.folded(from)
	if paid.size() > cost.size() or from.size() > cost.size():
		return false
	for part: Dictionary in [paid, from]:
		for item: Variant in part:
			if not cost.has(item) or not part[item] is int or part[item] <= 0 or part[item] > cost[item]:
				return false
	for item: String in cost:
		if paid.get(item, 0) + from.get(item, 0) != cost[item]:
			return false
	return true


func limited(peer: int, action: String, seconds := 0.24) -> bool:
	var key := Vector2i(peer, action.hash())
	if float(_last_action.get(key, -1.0)) + seconds > _elapsed:
		return true
	_last_action[key] = _elapsed
	return false


func forget_peer(peer: int) -> void:
	_cranks.erase(peer)
	_last_pulse.erase(peer)
	for key: Vector2i in _last_action.keys():
		if key.x == peer:
			_last_action.erase(key)


func invalidate() -> void:
	_dirty = true


static func _root(parents: Dictionary, id: int) -> int:
	while parents[id] != id:
		parents[id] = parents[parents[id]]
		id = parents[id]
	return id


static func _join(parents: Dictionary, a: int, b: int) -> bool:
	a = _root(parents, a)
	b = _root(parents, b)
	if a == b:
		return false
	parents[maxi(a, b)] = mini(a, b)
	return true


static func _bucket(at: Vector3) -> Vector3i:
	return Vector3i((at / REACH).floor())


## The building a piece stands on. Pieces on the ground or the sea floor share one,
## so a crank on the sand lights the lamp beside it.
func _site(p: Base.Piece, parts: Dictionary) -> int:
	var support := _support(p, parts)
	return support if support != 0 else GROUND


func _support(p: Base.Piece, parts: Dictionary) -> int:
	if Pieces.LIST[p.kind].slot != "free":
		return _root(parts, p.id) if parts.has(p.id) else 0
	var at := p.pos
	if Pieces.LIST[p.kind].get("small", false):
		var table := base.table_at(at)
		if table != null and table != p:
			at = table.pos
	var c := Pieces.cell_of(at + Vector3.UP * 0.2)
	if absf(at.y - Pieces.level_y(c.y)) > 0.25:
		return 0
	var id: int = base.slots.get(Base.key(c, 0), 0)
	if id == 0 and base.is_room(c):
		id = base.slots.get(Base.key(c, 1), 0)
	return _root(parts, id) if id != 0 else 0


func rebuild() -> void:
	_dirty = false
	_flow_dirty = false
	_balances.clear()
	devices.clear()
	_grids.clear()
	_grid_of.clear()
	_islands.clear()
	_routes.clear()
	_degree.clear()
	_solar.clear()
	_tide.clear()
	_leaf.clear()
	_warm.clear()
	_farms.clear()
	_totals.clear()
	_spent.clear()
	for p: Base.Piece in base.pieces.values():
		if KINDS.has(p.kind):
			devices[p.id] = p
	for id: int in _meters.keys():
		if not devices.has(id):
			_meters.erase(id)
	if devices.is_empty():
		wires.clear()
		_draw_wires()
		return

	var structure := {}
	for k: Vector4i in base.slots:
		var id: int = base.slots[k]
		structure[id] = id
	for k: Vector4i in base.slots:
		var id: int = base.slots[k]
		for link: Array in base._links(k):
			var there: int = base.slots.get(link[0], 0)
			if there != 0:
				_join(structure, id, there)

	var members := {}
	var close := {}
	var ids := devices.keys()
	ids.sort()
	for id: int in ids:
		var p: Base.Piece = devices[id]
		members[id] = id
		var support := _site(p, structure)
		var at := p.at()
		var k := _bucket(at)
		var buckets: Dictionary = close.get_or_add(support, {})
		for x in range(-1, 2):
			for y in range(-1, 2):
				for z in range(-1, 2):
					for other: int in buckets.get(k + Vector3i(x, y, z), []):
						if at.distance_squared_to(devices[other].at()) <= REACH * REACH:
							_join(members, id, other)
		var list: Array = buckets.get_or_add(k, [])
		list.append(id)
	# The existing wind turbine can still reach a whole workshop.
	for id: int in ids:
		var p: Base.Piece = devices[id]
		if p.kind != "turbine":
			continue
		var buckets: Dictionary = close.get(_site(p, structure), {})
		var lo := _bucket(p.pos - Vector3.ONE * Base.POWER_REACH)
		var hi := _bucket(p.pos + Vector3.ONE * Base.POWER_REACH)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					for other: int in buckets.get(Vector3i(x, y, z), []):
						if other != id and p.pos.distance_squared_to(devices[other].at()) < Base.POWER_REACH * Base.POWER_REACH:
							_join(members, id, other)
	_through_walls(members, ids)
	for id: int in ids:
		_islands[id] = _root(members, id)

	var old := wires
	wires = {}
	var branches := {}
	for id: int in ids:
		var p: Base.Piece = devices[id]
		if not is_port(p):
			continue
		var links: Variant = p.data.get("power_links", PackedInt32Array())
		if not links is PackedInt32Array:
			continue
		for to: int in links:
			var q: Base.Piece = devices.get(to)
			if wires.size() >= MAX_WIRES:
				break
			if to <= id or not is_port(q) or _degree.get(id, 0) >= WIRES_PER_POST or _degree.get(to, 0) >= WIRES_PER_POST or not span_ok(p, q):
				continue
			var wire := Vector2i(id, to)
			if wires.has(wire):
				continue
			wires[wire] = wires.size()
			_degree[id] = _degree.get(id, 0) + 1
			_degree[to] = _degree.get(to, 0) + 1
			if _join(members, id, to):
				var a: int = _islands[id]
				var b: int = _islands[to]
				branches.get_or_add(a, []).append([b, wire])
				branches.get_or_add(b, []).append([a, wire])
	for id: int in ids:
		var p: Base.Piece = devices[id]
		var root := _root(members, id)
		if not _grids.has(root):
			var grid := Grid.new()
			grid.id = root
			_grids[root] = grid
			_route(root, branches)
		var grid: Grid = _grids[root]
		_grid_of[id] = grid
		grid.members.append(id)
		var spec: Dictionary = KINDS[p.kind]
		if spec.has("make"):
			grid.sources.append(id)
		if spec.has("store"):
			grid.jars.append(id)
			grid.capacity += spec.store
			var charge := float(p.data.get("sparks", 0.0))
			p.data["sparks"] = clampf(charge, 0.0, spec.store) if is_finite(charge) else 0.0
			grid.charge += p.data.sparks
		if spec.has("draw"):
			grid.sinks.append(id)
		if spec.has("control"):
			grid.controls.append(id)
		if p.kind == "sunflower_panel" and multiplayer.is_server():
			_solar[id] = base.under_sky(p.pos)
		if p.kind == "tide_wheel" and multiplayer.is_server():
			var at := p.pos + Vector3.UP
			var depth := base._still_water(at) - at.y
			_tide[id] = tide_at(at, depth)
		if p.kind == SeaPower.LEAF and multiplayer.is_server():
			_leaf[id] = SeaPower.leaf_share(base, p.pos)
		if p.kind == SeaPower.CAP and multiplayer.is_server():
			_warm[id] = base.world.springs.power_at(p.pos)
		if p.kind == "garden_pump" and multiplayer.is_server():
			_farms[id] = [[], []]
	if not _farms.is_empty():
		_find_farms()
	for wire: Vector2i in _flow.keys():
		if not wires.has(wire):
			_flow.erase(wire)
	# A spark runs along a cable someone just hung, not along every cable as a world loads.
	_hung.clear()
	if wires.size() - old.size() <= 2:
		for wire: Vector2i in wires:
			if not old.has(wire):
				_hung[wire] = visual_time
	if old != wires:
		_draw_wires()
	for id: int in ids:
		if PowerLooks.BULBS.has(devices[id].kind):
			_bulb(devices[id])


## Under water a room's wall is no wall to sparks, and the sea carries them a bit further:
## whatever stands outside on the sea floor shares with the rooms within SEA_REACH.
func _through_walls(members: Dictionary, ids: Array) -> void:
	var indoors := {}
	var outside: Array[int] = []
	for id: int in ids:
		var at: Vector3 = devices[id].at()
		if at.y > -0.3:
			continue
		if base.is_room(Pieces.cell_of(at + Vector3.UP * 0.2)):
			indoors.get_or_add(_bucket(at), []).append(id)
		else:
			outside.append(id)
	if indoors.is_empty():
		return
	var far := ceili(SEA_REACH / REACH)
	for id: int in outside:
		var at: Vector3 = devices[id].at()
		var k := _bucket(at)
		for x in range(-far, far + 1):
			for y in range(-far, far + 1):
				for z in range(-far, far + 1):
					for other: int in indoors.get(k + Vector3i(x, y, z), []):
						if at.distance_squared_to(devices[other].at()) <= SEA_REACH * SEA_REACH:
							_join(members, id, other)


## Would something standing here share its sparks with a room?
func reaches_room(at: Vector3) -> bool:
	for p: Base.Piece in devices.values():
		if at.distance_squared_to(p.at()) <= SEA_REACH * SEA_REACH and base.is_room(Pieces.cell_of(p.at() + Vector3.UP * 0.2)):
			return true
	return false


func _route(root: int, branches: Dictionary) -> void:
	var todo: Array[int] = [root]
	var seen := {root: true}
	var path: Array[Array] = []
	var i := 0
	while i < todo.size():
		var at := todo[i]
		i += 1
		for edge: Array in branches.get(at, []):
			var to: int = edge[0]
			if not seen.has(to):
				seen[to] = true
				todo.append(to)
				path.append([to, at, edge[1]])
	path.reverse()
	_routes.append_array(path)


func _find_farms() -> void:
	var farms := {}
	for id: int in _farms:
		var k := _bucket(devices[id].pos)
		farms.get_or_add(k, []).append(id)
	for p: Base.Piece in base.pieces.values():
		var source := Waterworks.CAPACITY.has(p.kind)
		if not source and not Garden.bed(p.kind):
			continue
		var radius := Base.SPRINKLER_PIPE if source else Base.SPRINKLER_REACH
		var slot := 0 if source else 1
		var lo := _bucket(p.pos - Vector3.ONE * radius)
		var hi := _bucket(p.pos + Vector3.ONE * radius)
		for x in range(lo.x, hi.x + 1):
			for y in range(lo.y, hi.y + 1):
				for z in range(lo.z, hi.z + 1):
					for id: int in farms.get(Vector3i(x, y, z), []):
						if p.pos.distance_squared_to(devices[id].pos) <= radius * radius:
							_farms[id][slot].append(p)


## How well a sail turns there, 0 to 1. The same wind that moves the trees.
static func wind_at(pos: Vector3, time: float) -> float:
	return clampf(Wind.sample(pos, Wind.weather(time, Clock.DAY)).length(), 0.1, 1.0)


static func tide_at(pos: Vector3, depth: float) -> float:
	if depth <= 0.5:
		return 0.0
	var edge := Vector2(pos.x, pos.z).length()
	return minf(KINDS.tide_wheel.make, 1.7 + depth * 0.19 + clampf((edge - SeaMap.EDGE) * 0.18, 0.0, 2.0))


func tick(delta: float) -> void:
	_elapsed += delta
	_left -= delta
	if _left <= 0.0:
		_left += STEP
		step(STEP, Clock.now)


func fast_forward(seconds: float) -> void:
	_cranks.clear()
	var at := Clock.now - seconds
	while at < Clock.now:
		var span := minf(5.0, Clock.now - at)
		step(span, at + span * 0.5, at + span >= Clock.now)
		for p: Base.Piece in devices.values():
			if KINDS[p.kind].has("speed"):
				base._advance(p, span * Rules.much("growth"))
		at += span


func step(seconds: float, time: float, publish := true) -> void:
	if not multiplayer.is_server() or seconds <= 0.0:
		return
	if _dirty:
		rebuild()
	_active = self
	_step_seconds = seconds
	_spent.clear()
	_balances.clear()
	_rate.clear()
	if base.world != null:
		base.world.island_cable.sell(self, seconds)      # what nobody took in the last step
		base.world.island_cable.burn(seconds, time)
	var hands := _hands_on_cranks()
	var sun := Clock.sun(time)
	var under_rain := SeaPower.leaf_weather(time)
	var crew := {}
	for who: Player in base.world.players.values():
		if not who.asleep and not who.frozen:
			crew.get_or_add(_bucket(who.global_position), []).append(who)
	_last_made.clear()
	_speeds.clear()
	var demand := {}
	for grid: Grid in _grids.values():
		grid.made = 0.0
		grid.charge = 0.0
		grid.wanted = 0.0
		grid.open = true
		grid.dark = true
		var pots: Array[int] = []
		for id: int in grid.controls:
			var p: Base.Piece = devices[id]
			if p.kind == "power_switch":
				grid.open = grid.open and p.data.get("power_on", true)
			elif p.kind == "dusk_sensor" and p.data.get("power_on", true):
				grid.dark = sun <= 0.02
		for id: int in grid.sources:
			var p: Base.Piece = devices[id]
			var output: float = KINDS[p.kind].make
			match p.kind:
				"hand_crank": output *= hands.get(id, 0)
				"sunflower_panel": output *= maxf(0.0, sun) if _solar.get(id, false) else 0.0
				"sail_wheel", "turbine": output *= wind_at(p.at(), time)
				"tide_wheel": output = _tide.get(id, 0.0)
				SeaPower.LEAF: output *= maxf(0.0, sun) * _leaf.get(id, 0.0) * under_rain
				SeaPower.CAP: output = _warm.get(id, 0.0)
				SeaPower.POT:
					pots.append(id)              # only eats once we know how much is missing
					output = 0.0
			_last_made[id] = output
			grid.made += output
		for id: int in grid.jars:
			grid.charge += devices[id].data.sparks
		var need: Array[float] = [0.0, 0.0, 0.0, 0.0]
		for id: int in grid.sinks:
			var p: Base.Piece = devices[id]
			var spec: Dictionary = KINDS[p.kind]
			if _wants(p, spec, grid):
				var draw := draw_of(p)
				demand[id] = draw
				grid.wanted += draw
				need[SeaPower.rank(p.kind)] += draw
		for id: int in pots:
			var fill := grid.charge / grid.capacity if grid.capacity > 0.0 else -1.0
			_last_made[id] = ScrapPot.work(self, devices[id], grid.wanted + grid.outside / seconds > grid.made, fill, seconds, time)
			grid.made += _last_made[id]
		grid.outside = 0.0
		var low := grid.charge < grid.capacity * (SAVE_TILL if _saving.get(grid.id, false) else SAVE_AT)
		var saving := low and grid.made < grid.wanted and need[0] + need[1] > 0.0
		if saving and not _saving.get(grid.id, false) and need[2] + need[3] > 0.0 and publish:
			base.sea.tell_short(grid)
		_saving[grid.id] = saving
		var factors := _share_out(grid, need, seconds, saving)
		var served: float = factors[4]
		var surplus := grid.made * seconds - served
		var moved := _store(grid, surplus)
		grid.spare = maxf(surplus - moved, 0.0)
		var used := 1.0 - grid.spare / (grid.made * seconds) if grid.made > 0.0 else 0.0
		for id: int in grid.sources:
			_balance(id, _last_made[id] * used * seconds)
		for id: int in grid.sinks:
			var p: Base.Piece = devices[id]
			var spec: Dictionary = KINDS[p.kind]
			var share: float = factors[SeaPower.rank(p.kind)] if demand.has(id) else 0.0
			_rate[id] = share
			_balance(id, -float(demand.get(id, 0.0)) * share * seconds)
			if spec.has("speed"):
				var manual: bool = not Pieces.LIST[p.kind].get("power", false) or _operator_near(p.pos, crew)
				var by_hand := 1.0 if manual else 0.0
				# A weak grid can still turn a machine on its own.
				var speed := maxf(by_hand, float(spec.speed) * share)
				if manual:
					speed = lerpf(1.0, spec.speed, share)
				_speeds[id] = speed
			elif p.kind == "garden_pump" and share > 0.0:
				_water(p, seconds * share)
	base.water.step(seconds, time, publish)
	if publish:
		_publish(seconds)


## Most kinds always draw the same.
static func draw_of(p: Base.Piece) -> float:
	return PrintWork.draw(p) if p.kind == PrintData.PRINTER else float(KINDS[p.kind].draw)


## How well each rank is served, 0 to 1, lamps first and music last. The fifth number is
## the sparks that takes. While the grid saves, ranks 2 and 3 leave the jars alone.
static func _share_out(grid: Grid, need: Array[float], seconds: float, saving: bool) -> Array[float]:
	var out: Array[float] = [0.0, 0.0, 0.0, 0.0, 0.0]
	var fresh := grid.made * seconds
	var stored := grid.charge
	for rank in 4:
		var want := need[rank] * seconds
		if want <= 0.0:
			continue
		var got := minf(want, fresh)
		fresh -= got
		if not saving or rank < 2:
			var more := minf(want - got, stored)
			stored -= more
			got += more
		out[rank] = got / want
		out[4] += got
	return out


func _wants(p: Base.Piece, spec: Dictionary, grid: Grid) -> bool:
	if spec.get("external", false):
		return false
	if p.kind == SeaPower.FISH:
		return grid.open and p.data.get("power_on", true) and base.sea.somebody_swims(p.pos)
	if spec.has("speed"):
		return grid.open and (BrassWork.carving(p) if p.data.has("made") else not p.data.get("queue", []).is_empty())
	if not grid.open or (spec.get("light", false) and (not grid.dark or p.data.get("neighbour_dark", false))) or not p.data.get("power_on", p.kind != "music_box"):
		return false
	if p.kind == GrowShelf.KIND and not GrowShelf.growing(p):
		return false                   # the lamps rest over empty troughs
	return p.kind != "garden_pump" or _pump_ready(p.id) or base.world != null and base.world.diving.pump_needed(p.pos)


func _operator_near(at: Vector3, crew: Dictionary) -> bool:
	var k := _bucket(at)
	for x in range(-1, 2):
		for y in range(-1, 2):
			for z in range(-1, 2):
				for who: Player in crew.get(k + Vector3i(x, y, z), []):
					if who.global_position.distance_squared_to(at) < USE_REACH * USE_REACH:
						return true
	return false


func speed(p: Base.Piece) -> float:
	if not KINDS.get(p.kind, {}).has("speed"):
		return 1.0
	var fallback := 0.0 if Pieces.LIST[p.kind].get("power", false) else 1.0
	if multiplayer.is_server():
		return _speeds.get(p.id, fallback)
	return float(_meters.get(p.id, Vector4i(0, 0, 0, roundi(fallback * 100))).w) * 0.01


# Positive amounts charge the jars, negative amounts draw from them.
func _store(grid: Grid, amount: float) -> float:
	var room := grid.capacity - grid.charge if amount >= 0.0 else grid.charge
	if room <= 0.0 or is_zero_approx(amount):
		return 0.0
	var moved := clampf(amount, -grid.charge, grid.capacity - grid.charge)
	var share := moved / room
	for id: int in grid.jars:
		var p: Base.Piece = devices[id]
		var max_charge: float = KINDS[p.kind].store
		var before: float = p.data.sparks
		var space := max_charge - before if amount > 0.0 else before
		p.data.sparks = clampf(before + space * share, 0.0, max_charge)
		_balance(id, before - p.data.sparks)
	grid.charge = clampf(grid.charge + moved, 0.0, grid.capacity)
	return moved


func _balance(id: int, amount: float) -> void:
	if not is_zero_approx(amount):
		var island: int = _islands[id]
		_balances[island] = _balances.get(island, 0.0) + amount


## Code consumers can draw up to their registered rate per step.
static func take(piece_id: int, amount: float) -> float:
	if not is_instance_valid(_active) or not Net.active or not _active.multiplayer.is_server() or not is_finite(amount) or amount <= 0.0:
		return 0.0
	return _active._take(piece_id, amount)


func _take(id: int, amount: float) -> float:
	if _dirty or not _grid_of.has(id):
		return 0.0
	var spec: Dictionary = KINDS[devices[id].kind]
	var grid: Grid = _grid_of[id]
	if not spec.get("external", false) or not grid.open:
		return 0.0
	var used: float = _spent.get(id, 0.0)
	var wanted := minf(amount, maxf(0.0, float(spec.draw) * _step_seconds - used))
	grid.wanted += wanted / _step_seconds
	grid.outside += wanted
	var direct := minf(wanted, grid.spare)
	grid.spare -= direct
	var resting: bool = _saving.get(grid.id, false) and SeaPower.rank(devices[id].kind) >= 2
	var got := direct - (0.0 if resting else _store(grid, direct - wanted))
	if got > 0.0:
		_spent[id] = used + got
		_rate[id] = (used + got) / (float(spec.draw) * _step_seconds)
		_balance(id, -got)
		if direct > 0.0:
			for source: int in grid.sources:
				_balance(source, direct * _last_made.get(source, 0.0) / grid.made)
		_flow_dirty = true
	return got


## Puts sparks into the jars of the grid this piece is on: a submarine's jar emptied at
## its dock, a pocket jar poured out. Returns how many fitted. The other way round is
## take() for a registered consumer, at its own rate, or draw_off() for all at once.
static func give(piece_id: int, amount: float) -> float:
	if not is_instance_valid(_active) or not Net.active or not _active.multiplayer.is_server() or not is_finite(amount) or amount <= 0.0:
		return 0.0
	return _active._pour(piece_id, amount)


func _pour(id: int, amount: float) -> float:
	if _dirty:
		rebuild()
	var grid: Grid = _grid_of.get(id)
	if grid == null:
		return 0.0
	_flow_dirty = true
	return _store(grid, amount)


## Host: takes up to that many sparks out of the grid's jars. Returns how many came.
func draw_off(id: int, amount: float) -> float:
	return -_pour(id, -amount) if is_finite(amount) and amount > 0.0 else 0.0


## Sparks in the jars of the grid a piece is on, and how many fit. Every player knows it.
func stock(id: int) -> Vector2:
	var grid: Grid = _grid_of.get(id)
	var now: Vector4i = _totals.get(grid.id, Vector4i.ZERO) if grid != null else Vector4i.ZERO
	return Vector2(now.z, now.w)


func own_charge(p: Base.Piece) -> float:
	return float(p.data.get("sparks", 0.0)) if multiplayer.is_server() else _meters.get(p.id, Vector4i.ZERO).z * float(KINDS[p.kind].store) * 0.01


func _pump_ready(id: int) -> bool:
	var farm: Array = _farms.get(id, [[], []])
	var water := false
	for p: Base.Piece in farm[0]:
		if p.data.get("water", 0) > 0:
			water = true
			break
	if water:
		for p: Base.Piece in farm[1]:
			if Garden.wants_water(p):
				return true
	return false


func _water(p: Base.Piece, seconds: float) -> void:
	var time := float(_wet_work.get(p.id, 0.0)) + seconds
	if time < 4.0:
		_wet_work[p.id] = time
		return
	_wet_work[p.id] = time - 4.0
	var farm: Array = _farms[p.id]
	var barrels: Array[Base.Piece] = []
	var dry: Array[Base.Piece] = []
	for b: Base.Piece in farm[0]:
		if b.data.get("water", 0) > 0:
			barrels.append(b)
	for planter: Base.Piece in farm[1]:
		if Garden.wants_water(planter):
			dry.append(planter)
	base._sprinkle(p, barrels, dry)


func _hands_on_cranks() -> Dictionary:
	var hands := {}
	for peer: int in _cranks.keys():
		var held: Array = _cranks[peer]
		var p: Base.Piece = devices.get(held[0])
		if held[1] <= _elapsed or not _near(peer, p, USE_REACH):
			_cranks.erase(peer)
		else:
			hands[p.id] = mini(2, hands.get(p.id, 0) + 1)
	return hands


func _near(peer: int, p: Base.Piece, reach: float) -> bool:
	var who: Player = base.world.players.get(peer)
	return p != null and who != null and not who.asleep and not who.frozen and who.eye().distance_squared_to(p.at() + Vector3.UP * 0.7) <= reach * reach


func crank(id: int) -> void:
	if available():
		_pulse.rpc_id(1, id)


@rpc("any_peer", "unreliable", "call_local")
func _pulse(id: int) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var peer := Net.sender()
	if _elapsed < float(_last_pulse.get(peer, -1.0)) + 0.15:
		return
	var p: Base.Piece = base.pieces.get(id)
	_last_pulse[peer] = _elapsed
	if p != null and p.kind == "hand_crank" and _near(peer, p, USE_REACH):
		if _cranks.get(peer, [0])[0] != id and Net.ask_mods("on_power_use", [peer, p.id, p.kind]):
			return
		_cranks[peer] = [id, _elapsed + CRANK_LEASE]


static func is_port(p: Base.Piece) -> bool:
	return p != null and KINDS.get(p.kind, {}).has("port")


static func pin(p: Base.Piece) -> Vector3:
	return p.at() + Vector3.UP * float(KINDS[p.kind].port)


static func span_ok(a: Base.Piece, b: Base.Piece) -> bool:
	var gap := pin(a).distance_squared_to(pin(b))
	return gap >= 0.25 and gap <= WIRE_REACH * WIRE_REACH


static func pair(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


func cable_why(a: int, b: int) -> String:
	var first: Base.Piece = base.pieces.get(a)
	var last: Base.Piece = base.pieces.get(b)
	if not is_port(first) or not is_port(last):
		return PowerWords.not_an_end(first if not is_port(first) else last)
	if a == b:
		return "Pick a different post or box"
	if not span_ok(first, last):
		return "Those ends are too far apart"
	var who := base.world.me
	if who != null and (who.eye().distance_to(pin(first)) > END_REACH or who.eye().distance_to(pin(last)) > END_REACH):
		return "Stand within reach of both ends"
	if not wires.has(pair(a, b)) and (wires.size() >= MAX_WIRES or _degree.get(a, 0) >= WIRES_PER_POST or _degree.get(b, 0) >= WIRES_PER_POST):
		return "There is no room for another cable"
	return ""


func connect_ends(a: int, b: int) -> String:
	if not available():
		return "This world has no spark grid"
	var why := cable_why(a, b)
	if why:
		return why
	var wire := pair(a, b)
	var remove := wires.has(wire)
	var cost := _cable_refund(wire) if remove else Base.price("power_cable", 0)
	var pay := [{}, {}] if remove else base.split_cost(cost, base.world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	if remove and not Save.room_for(cost):
		return "Your pack is full"
	Save.take(pay[0])
	if rpc_id(1, &"_wire", wire.x, wire.y, remove, pay[0], pay[1]) != OK:
		Save.give(pay[0])
		return "Could not reach the host"
	return ""


@rpc("any_peer", "reliable", "call_local")
func _wire(a: int, b: int, remove: bool, paid: Dictionary, from: Dictionary) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	var peer := Net.sender()
	if not base.world.players.has(peer):
		return
	var cost := Base.price("power_cable", 0)
	if not paid_for({} if remove else cost, paid, from):
		base._refund.rpc_id(peer, paid, "Check the materials")
		return
	if limited(peer, "wire"):
		base._refund.rpc_id(peer, paid, "Give it a moment")
		return
	if _dirty:
		rebuild()
	var first: Base.Piece = base.pieces.get(a)
	var last: Base.Piece = base.pieces.get(b)
	var wire := Vector2i(a, b)
	var why := ""
	if not Ideas.has(Ideas.for_piece("power_cable")):
		why = Ideas.price_text(Ideas.for_piece("power_cable"))
	elif a >= b or not is_port(first) or not is_port(last) or not span_ok(first, last):
		why = "Those ends cannot be joined"
	elif not _near_pin(peer, first) or not _near_pin(peer, last):
		why = "Stand within reach of both ends"
	elif wires.has(wire) != remove:
		why = "The cable has already changed"
	elif not remove and (wires.size() >= MAX_WIRES or _degree.get(a, 0) >= WIRES_PER_POST or _degree.get(b, 0) >= WIRES_PER_POST):
		why = "There is no room for another cable"
	if why.is_empty():
		var veto: Variant = Net.ask_mods("on_take_down" if remove else "on_build", [peer, "power_cable"] if remove else [peer, "power_cable", (pin(first) + pin(last)) * 0.5])
		if veto is String:
			why = veto
	if why.is_empty() and not remove and not base._pull(from, base.world.players[peer].global_position):
		why = "Someone else just used those materials"
	if why:
		base._refund.rpc_id(peer, paid, why)
		return
	var links: PackedInt32Array = first.data.get("power_links", PackedInt32Array())
	var costs: Dictionary = first.data.get_or_add("cable_costs", {})
	if remove:
		cost = _cable_refund(wire)
		links.remove_at(links.find(b))
		costs.erase(b)
	else:
		links.append(b)
		costs[b] = cost
	first.data["power_links"] = links
	invalidate()
	base._tell(first)
	if remove:
		base._give.rpc_id(peer, cost)


func _near_pin(peer: int, p: Base.Piece) -> bool:
	var who: Player = base.world.players.get(peer)
	return who != null and not who.asleep and not who.frozen and who.eye().distance_to(pin(p)) <= END_REACH


func toggle(p: Base.Piece, peer: int) -> void:
	var spec: Dictionary = KINDS.get(p.kind, {})
	if not (spec.get("control", false) or spec.get("toggle", false)) or limited(peer, "power switch") or not _near(peer, p, USE_REACH):
		return
	var veto: Variant = Net.ask_mods("on_power_use", [peer, p.id, p.kind])
	if veto is String and veto:
		base._refund.rpc_id(peer, {}, veto)
		return
	p.data["power_on"] = not p.data.get("power_on", p.kind != "music_box")
	base._tell(p)


func wire_count(id: int) -> int:
	if _dirty:
		rebuild()
	return _degree.get(id, 0)


func _cable_refund(wire: Vector2i) -> Dictionary:
	var first: Base.Piece = base.pieces[wire.x]
	return first.data.get("cable_costs", {}).get(wire.y, Pieces.cost_of("power_cable", 0))


func add_cable_refunds(id: int, cost: Dictionary) -> void:
	if _dirty:
		rebuild()
	for wire: Vector2i in wires:
		if id == wire.x or id == wire.y:
			var paid := _cable_refund(wire)
			for item: String in paid:
				cost[item] = cost.get(item, 0) + paid[item]


func forget_piece(piece: Base.Piece) -> void:
	if is_port(piece):
		for p: Base.Piece in devices.values():
			var links: PackedInt32Array = p.data.get("power_links", PackedInt32Array())
			var i := links.find(piece.id)
			if i >= 0:
				links.remove_at(i)
				p.data["power_links"] = links
				if p.data.has("cable_costs"):
					p.data.cable_costs.erase(piece.id)
	_meters.erase(piece.id)
	_sounds.erase(piece.id)
	_wet_work.erase(piece.id)
	invalidate()


func _draw_wires() -> void:
	if wires.is_empty():
		_batch.multimesh = null
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = PowerLooks.cable_mesh()
	mm.instance_count = wires.size()
	for wire: Vector2i in wires:
		var a := pin(devices[wire.x])
		var way := pin(devices[wire.y]) - a
		var right := way.normalized()
		var across := right.cross(Vector3.UP if absf(right.y) < 0.99 else Vector3.BACK).normalized()
		var up := across.cross(right)
		mm.set_instance_transform(wires[wire], Transform3D(Basis(way, up, across), a))
		mm.set_instance_custom_data(wires[wire], Color(float(_flow.get(wire, 0)) * 0.01, _hung.get(wire, -100.0), 0))
	_batch.multimesh = mm


func _publish(seconds: float) -> void:
	var meters := PackedInt32Array()
	var sums := PackedInt32Array()
	for grid: Grid in _grids.values():
		var reading := Vector4i(roundi(grid.made * 10.0), roundi(grid.wanted * 10.0), roundi(grid.charge), roundi(grid.capacity))
		if _totals.get(grid.id) != reading:
			_totals[grid.id] = reading
			sums.append_array(PackedInt32Array([grid.id, reading.x, reading.y, reading.z, reading.w]))
		for id: int in grid.members:
			var p: Base.Piece = devices[id]
			var cap: float = KINDS[p.kind].get("store", 0.0)
			var charge := 100.0 * float(p.data.get("sparks", 0.0)) / cap if cap > 0.0 else 0.0
			var row := Vector4i(roundi(_last_made.get(id, 0.0) * 10.0), roundi(_rate.get(id, 0.0) * 100.0), roundi(charge), roundi(_speeds.get(id, 0.0) * 100.0))
			if _meters.get(id) != row:
				_meters[id] = row
				_apply(id)
				meters.append_array(PackedInt32Array([id, row.x, row.y, row.z, row.w]))
	_send_changes(meters, sums, _wire_readings(seconds))


func _wire_readings(seconds: float) -> PackedInt32Array:
	_flow_dirty = false
	var flows := PackedInt32Array()
	var active_wires := {}
	var flow := _balances.duplicate()
	for path: Array in _routes:
		var net: float = flow.get(path[0], 0.0)
		flow[path[1]] = flow.get(path[1], 0.0) + net
		var wire: Vector2i = path[2]
		active_wires[wire] = true
		var glow := clampi(roundi(absf(net) * 55.0 / seconds), 0, 100)
		if int(_flow.get(wire, 0)) != glow:
			_set_flow(wire, glow)
			flows.append_array(PackedInt32Array([wire.x, wire.y, glow]))
	for wire: Vector2i in _flow:
		if not active_wires.has(wire) and _flow[wire] != 0:
			_set_flow(wire, 0)
			flows.append_array(PackedInt32Array([wire.x, wire.y, 0]))
	return flows


func _send_changes(meters: PackedInt32Array, sums: PackedInt32Array, flows: PackedInt32Array) -> void:
	if meters.is_empty() and sums.is_empty() and flows.is_empty():
		return
	for peer: int in multiplayer.get_peers():
		if Net.people.get(peer, {}).get("power", false):
			_readings.rpc_id(peer, meters, sums, flows)


func _set_flow(wire: Vector2i, glow: int) -> void:
	_flow[wire] = glow
	if wires.has(wire) and _batch.multimesh != null:
		_batch.multimesh.set_instance_custom_data(wires[wire], Color(glow * 0.01, _hung.get(wire, -100.0), 0))


func send_to(peer: int) -> void:
	if not Net.people.get(peer, {}).get("power", false):
		return
	var meters := PackedInt32Array()
	var sums := PackedInt32Array()
	var flows := PackedInt32Array()
	for id: int in _meters:
		var row: Vector4i = _meters[id]
		meters.append_array(PackedInt32Array([id, row.x, row.y, row.z, row.w]))
	for id: int in _totals:
		var row: Vector4i = _totals[id]
		sums.append_array(PackedInt32Array([id, row.x, row.y, row.z, row.w]))
	for wire: Vector2i in _flow:
		flows.append_array(PackedInt32Array([wire.x, wire.y, _flow[wire]]))
	_readings.rpc_id(peer, meters, sums, flows)


@rpc("authority", "reliable")
func _readings(meters: PackedInt32Array, sums: PackedInt32Array, flows: PackedInt32Array) -> void:
	if meters.size() % 5 or sums.size() % 5 or flows.size() % 3:
		return
	if meters.size() > Base.MAX_PIECES * 5 or sums.size() > Base.MAX_PIECES * 5 or flows.size() > MAX_WIRES * 3:
		return
	if _dirty:
		rebuild()
	for i in range(0, meters.size(), 5):
		var id := meters[i]
		if devices.has(id):
			_meters[id] = Vector4i(meters[i + 1], meters[i + 2], meters[i + 3], meters[i + 4])
			_apply(id)
	for i in range(0, sums.size(), 5):
		_totals[sums[i]] = Vector4i(sums[i + 1], sums[i + 2], sums[i + 3], sums[i + 4])
	for i in range(0, flows.size(), 3):
		_set_flow(Vector2i(flows[i], flows[i + 1]), flows[i + 2])


func _apply(id: int) -> void:
	var p: Base.Piece = devices[id]
	var row: Vector4i = _meters[id]
	PowerLooks.reading(p, row, visual_time)
	GrowShelf.glow(base, p)
	if PowerLooks.BULBS.has(p.kind):
		_bulb(p)
	if p.kind == "hand_crank":
		if row.x > 0:
			_sounds[id] = p
		else:
			_sounds.erase(id)
	elif p.kind == "music_box":
		_sounds[id] = p


func dress(p: Base.Piece) -> void:
	var cap: float = KINDS.get(p.kind, {}).get("store", 0.0)
	var jar := roundi(100.0 * clampf(float(p.data.get("sparks", 0.0)) / cap, 0.0, 1.0)) if cap > 0.0 else 0
	PowerLooks.reading(p, _meters.get(p.id, Vector4i(0, 0, jar, 0)), visual_time)
	if PowerLooks.BULBS.has(p.kind):
		_bulb(p)


func _bulb(p: Base.Piece) -> void:
	var grid: Grid = _grid_of.get(p.id)
	PowerLooks.bulb(p, grid != null and PowerWords.supplied(grid), _meters.get(p.id, Vector4i.ZERO))


## What's wrong with this one, over its key, or "".
func trouble(p: Base.Piece) -> String:
	return PowerWords.trouble(self, p)


## The prompt for pieces known by name, with how they're doing.
func title(p: Base.Piece) -> String:
	return PowerWords.title(self, p)


static func _number(tenths: int) -> String:
	return "%.1f" % (tenths * 0.1) if tenths % 10 else "%d" % (tenths / 10)


func _process(delta: float) -> void:
	if _dirty:
		rebuild()
	if devices.is_empty():
		return
	visual_time += delta
	PowerLooks.sky(visual_time, Clock.sun(), Clock.part())
	_effects_left -= delta
	if _effects_left <= 0.0:
		_effects_left = 0.72
		if _flow_dirty:
			_publish(STEP)
		var camera := get_viewport().get_camera_3d()
		for p: Base.Piece in _sounds.values():
			if p.kind == "hand_crank":
				PowerLooks.ratchet(p)
			else:
				var row: Vector4i = _meters.get(p.id, Vector4i.ZERO)
				PowerLooks.music(p, row.y * 0.01, camera)
