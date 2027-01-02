class_name Base
extends Node3D
## Everything players have built. The host owns the list, checks every request
## and runs the machines; everyone else mirrors it.

signal gave(items: Dictionary)                    # to this player
signal gave_fish(species: int, weight: float)
signal said(text: String)
signal piece_changed(id: int)
signal woke_up()
signal nodded_off(asleep: int, needed: int)

const MAX_LEG := 9.0
const MAX_POD_LEG := 11.0
const DOOR_WIDE := 1.75               # how far a door swings
const LEG := 0.17                     # half a leg, and a little air
const PLANTS := 1.25                  # as high as anything in a bed grows
const MAX_CUT := 1.4             # ground this far above a floor gets dug away for it
const DOORSTEP := 0.8            # rock cleared in front of an opening
const DUG_STONE := 4              # rock you get out of every room
const FLOOR_REACH := 2            # what one more cell out costs: floors are heavy,
const POD_REACH := 1              # water carries pods,
const FLOOR_LIMIT := 6            # and these are as far as each can go
const POD_LIMIT := 12
const MAX_PIECES := 2000
const TOP_LEVEL := 6
const DEEPEST := -80
const NEARBY := 14.0              # chests this close count when building and crafting
const CHEST_SLOTS := 24
const QUEUE := 20
const POWER_REACH := 18.0
const POWER_LOAD := 5             # machines per wind turbine
const TRAP_ROOM := FishTraps.ROOM
const SMOKE_TILE := 24.0
const SPRINKLER_REACH := 4.5
const SPRINKLER_FAR := 9.0         # with sparks beside it
const SPRINKLER_PIPE := 9.0
const PIER := -1                  # stands in for the pier in the slot table
const DRY := -1000.0              # "water level" where there is no water


class Piece:
	var id := 0
	var kind := ""
	var cell := Vector3i.ZERO
	var dir := 0
	var pos := Vector3.ZERO       # free pieces only
	var yaw := 0.0
	var data := {}
	var node: Node3D
	var parts := {}               # moving or changing bits of the model

	func at() -> Vector3:
		return pos if Pieces.LIST[kind].slot == "free" else Pieces.center(cell)


# A separate node keeps the Base RPC list compatible with older games.
class Progress extends Node:
	@rpc("authority", "reliable", "call_local")
	func placed(what: String) -> void:
		Save.tally_up(what)

	@rpc("authority", "reliable", "call_local")
	func trapped(species: int, weight: float) -> void:
		Save.add_fish(species, weight)
		var base: Base = get_parent()
		base.gave_fish.emit(species, weight)


var world: World
var pieces := {}                  # id -> Piece
var _free_by_cell := {}           # Vector2i -> what stands free there, see _standing
var _free_stale := true
var strangers: Array = []         # saved pieces this copy cannot load
var slots := {}                   # Vector4i(cell, slot) -> id. 0 plane, 1 volume, 2 +x edge, 3 +z edge
var rooms := {}                   # cell -> kind of the closed, dry room in it
var strength := {}                # slot -> cells away from solid support
var unpowered := {}               # animation in older hosts
var power := Power.new()
var water := Waterworks.new()
var animals := Animals.new()
var _pet_fish_views := PetFish.new()
var kitchen := Kitchen.new()
var farm := SeaAnimals.new()
var stand := FarmStand.new()
var tidy := Tidy.new()                # crabs, basket lines, signs and putting away: src/tidy
var sea := SeaPower.new()              # sparks for a home on the sea floor
var _animated := {}
var _making := Making.new()
var cleared := {}                 # cells where a floor is set into the ground
var sleepers := {}                # host: peer -> bed
var _next_id := 1
var _tick_left := 0.0
var _wood: ShaderMaterial
var _pool: ShaderMaterial
var _swim: ShaderMaterial
var _tank_glass: StandardMaterial3D
var _stained := {}
var _dry_map: ImageTexture
var _dug_map: ImageTexture
var _door_map: ImageTexture
var _floor_map: ImageTexture
var _glass: StandardMaterial3D
var _wind_rooms := {}
var garden_last := {}
var _smoke_sources := {}
var _smoke_tiles := {}
var _smoke_dirty := {}
var _progress := Progress.new()
var _homely_effects := {}
var _homely_tick := 0.0
var _use_serial := 0
var _use_pending: Dictionary = {}
var room_requests := RoomRequests.new()
var room_surfaces := RoomSurfaces.new()
var deck := DeckLife.new()        # decks and piers: src/deck
var reef := ReefLife.new()        # what lives in and around the rooms under water
var bundles := Bundles.new()      # what somebody put down: src/player/bundles.gd
var own_plants := OwnGarden.new() # plants people grew themselves: src/own_plants


func _ready() -> void:
	_progress.name = "CharacterProgress"
	add_child(_progress)
	power.name = "Power"
	add_child(power)
	water.name = "Waterworks"
	add_child(water)
	room_surfaces.name = "RoomSurfaces"
	add_child(room_surfaces)
	deck.name = "Deck"
	deck.base = self
	add_child(deck)
	animals.name = "Animals"
	animals.base = self
	add_child(animals)
	kitchen.name = "Kitchen"
	add_child(kitchen)
	farm.name = "SeaFarm"
	farm.base = self
	add_child(farm)
	reef.name = "ReefLife"
	reef.base = self
	add_child(reef)
	stand.name = "FarmStand"
	stand.base = self
	add_child(stand)
	tidy.name = "Tidy"
	add_child(tidy)
	sea.name = "SeaPower"
	add_child(sea)
	bundles.base = self
	add_child(bundles)
	own_plants.name = "OwnPlants"
	own_plants.base = self
	add_child(own_plants)
	Net.left.connect(func(peer: int, _who: String) -> void:
		power.forget_peer(peer)
		room_requests.forget(peer)
		garden_last.erase(peer))
	_wood = Scenery.material()
	_pool = ShaderMaterial.new()
	_pool.shader = preload("res://shaders/pool.gdshader")
	_glass = StandardMaterial3D.new()
	_glass.albedo_color = Color(0.75, 0.95, 1.0, 0.16)
	_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_glass.roughness = 0.1
	_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_tank_glass = _glass.duplicate()
	_tank_glass.albedo_color = Color(0.5, 0.88, 0.98, 0.2)
	_swim = FishLook.skin()
	_clear_slots()


func _clear_slots() -> void:
	slots.clear()
	rooms.clear()
	for z in range(-20, -9):
		slots[Vector4i(0, 0, z, 0)] = PIER
	_measure()


func reset() -> void:
	room_surfaces.clear()
	deck.clear()
	animals.clear_pieces()
	_pet_fish_views.clear()
	for p: Piece in pieces.values():
		if p.node != null:
			p.node.queue_free()
	pieces.clear()
	_free_stale = true
	strangers.clear()
	for tile: MultiMeshInstance3D in _smoke_tiles.values():
		tile.queue_free()
	_smoke_sources.clear()
	_smoke_tiles.clear()
	_smoke_dirty.clear()
	_animated.clear()
	_homely_effects.clear()
	_making.clear()
	unpowered.clear()
	power.clear()
	sea.reset()
	water.clear()
	kitchen.clear()
	stand.forget()
	tidy.clear()
	farm.clear()
	reef.clear()
	world.weather.invalidate()
	world.diving.clear_stations()
	sleepers.clear()
	garden_last.clear()
	_next_id = 1
	_clear_slots()
	_update_holes()


# ------------------------------------------------------------------ the grid

static func key(c: Vector3i, slot: int) -> Vector4i:
	return Vector4i(c.x, c.y, c.z, slot)


static func edge_key(c: Vector3i, dir: int) -> Vector4i:
	match dir:
		0: return key(c, 2)
		1: return key(c, 3)
		2: return key(c + Vector3i(-1, 0, 0), 2)
	return key(c + Vector3i(0, 0, -1), 3)


## Free building still uses the sapling that goes in the ground.
static func price(kind: String, level: int) -> Dictionary:
	return {} if Rules.on("free_building") and not Trees.SECONDS.has(kind) and not kind in RacePieces.RIBBONS and not NightCards.ours(kind) and not GreatThings.ours(kind) and not GreatHoard.ours(kind) else Pieces.cost_of(kind, level)


## Every slot a piece takes. Only a dome takes more than one.
static func slot_keys(kind: String, c: Vector3i, dir: int) -> Array[Vector4i]:
	if kind != ReefHome.DOME:
		return [slot_key(kind, c, dir)]
	var out: Array[Vector4i] = []
	for cell in ReefRooms.cells(kind, c):
		out.append(key(cell, 1))
	return out


static func slot_key(kind: String, c: Vector3i, dir: int) -> Vector4i:
	match Pieces.LIST[kind].slot:
		"plane": return key(c, 0)
		"volume": return key(c, 1)
	return edge_key(c, dir)


## A piece by its number. Below zero they stand aboard the Coconut: src/ship/coco_things.gd.
func piece_of(id: int, peer := 0) -> Piece:
	if id >= 0:
		return pieces.get(id)
	var ship: Ship = world.shipyard.ships.get(-id >> 16)
	return world.shipyard.things.piece(id) if ship != null and (peer == 0 or ship.rider(peer) >= 0) else null


func piece_in(k: Vector4i) -> Piece:
	return pieces.get(slots.get(k, 0))


func kind_in(k: Vector4i) -> String:
	var id: int = slots.get(k, 0)
	if id == PIER:
		return "floor"
	return pieces[id].kind if id > 0 else ""


## A room of glass under water: a pod or a dome.
func is_pod(c: Vector3i) -> bool:
	return rooms.has(c) and rooms[c] != "dug"


func is_dug(c: Vector3i) -> bool:
	return rooms.get(c, "") == "dug"


## A closed, dry room: glass in the water or a room in the rock.
func is_room(c: Vector3i) -> bool:
	return rooms.has(c)


func wind_room(at: Vector3) -> bool:
	var cell := Pieces.cell_of(at)
	return is_room(cell) or _wind_rooms.has(cell) or Greenhouse.covers(self, at) or Tower.inside(self, at)


func _update_wind_rooms() -> void:
	_wind_rooms.clear()
	var covered := {}
	for p: Piece in pieces.values():
		if Pieces.role(p.kind) in ["roof", "floor", "hatch"]:
			covered[p.cell - Vector3i.UP] = true
	var visited := {}
	for first: Vector3i in covered:
		if visited.has(first):
			continue
		var room: Array[Vector3i] = [first]
		visited[first] = true
		var open := false
		var i := 0
		while i < room.size():
			var cell := room[i]
			i += 1
			for d in 4:
				if Pieces.role(kind_in(edge_key(cell, d))) in ["wall", "window", "door"]:
					continue
				var side := cell + Pieces.DIRS[d]
				if not covered.has(side):
					open = true
				elif not visited.has(side):
					visited[side] = true
					room.append(side)
		if not open:
			for cell in room:
				_wind_rooms[cell] = true


func _wind_mesh(p: Piece, mesh: MeshInstance3D) -> void:
	mesh.set_meta("wind", true)
	mesh.extra_cull_margin = maxf(mesh.extra_cull_margin, 0.85)
	mesh.set_instance_shader_parameter("wind_shelter", world.wind_sheltered(p.at() + Vector3.UP * 0.65))
	mesh.set_instance_shader_parameter("tended", true)       # the seasons leave players' plants their own colours


## What's just past one side of a cell: "rock", "wet" or "open".
func beyond(c: Vector3i, dir: int) -> String:
	var at := Pieces.center(c) + Vector3(Pieces.DIRS[dir]) * 2.1
	var wet := false
	for up: float in [0.8, 1.6]:
		var p := at + Vector3(0, up, 0)
		if world.is_rock(p):
			return "rock"
		wet = wet or p.y < _still_water(p)
	return "wet" if wet else "open"


## Like water_level, but without waves, so everyone agrees on it.
func _still_water(p: Vector3) -> float:
	if in_air(Pieces.cell_of(p), p):
		return DRY
	var line := world.caves.air_line(p)
	return 0.35 if is_nan(line) else line


## In a dug room, or in the last bit of rock cleared in front of its opening.
func in_dug(p: Vector3) -> bool:
	var c := Pieces.cell_of(p)
	if is_dug(c) or cleared.has(c):
		return true
	var at := Pieces.center(c)
	for d in 4:
		var way := Vector3(Pieces.DIRS[d])
		if (p - at).dot(way) > 1.5 - DOORSTEP and is_dug(c + Pieces.DIRS[d]) and side_open(c + Pieces.DIRS[d], (d + 2) % 4):
			return true
	return false


## Can you walk through this side of a room?
func side_open(c: Vector3i, dir: int) -> bool:
	if is_room(c + Pieces.DIRS[dir]):
		return true
	return is_dug(c) and beyond(c, dir) == "open"


## Slots this one touches: [slot, cost]. Reaching sideways costs, up and down is free.
func _links(k: Vector4i, kind := "", dir := 0) -> Array:
	var c := Vector3i(k.x, k.y, k.z)
	var up := Vector3i(0, 1, 0)
	var out: Array = []
	if kind.is_empty():
		kind = kind_in(k)
		var p := piece_in(k)
		dir = p.dir if p != null else 0
	kind = Pieces.role(kind)
	match k.w:
		0:
			for d in 4:
				var side := c + Pieces.DIRS[d]
				out.append([key(side, 0), FLOOR_REACH])
				var dock := piece_in(key(side, 1))
				if dock != null and ShipDock.on_surface(dock.kind) and dock.dir == (d + 2) % 4:
					out.append([key(side, 1), 0])
				out.append([edge_key(c, d), 0])
				out.append([edge_key(c - up, d), 0])
				# Stairs that arrive at this floor from below.
				var below := piece_in(key(side - up, 1))
				if below != null and Pieces.role(below.kind) == "stairs" and Pieces.DIRS[below.dir] == -Pieces.DIRS[d]:
					out.append([key(side - up, 1), 0])
			out.append([key(c, 1), 0])
			if is_room(c - up):
				out.append([key(c - up, 1), 0])
		1:
			if kind == "pod" and kind_in(k) == ReefHome.DOME:
				ReefRooms.links(self, c, out)
			if kind == "stairs":
				out.append([key(c, 0), 0])
				out.append([key(c + Pieces.DIRS[dir] + up, 0), 0])
			elif ShipDock.on_surface(kind):
				out.append([key(c + Pieces.DIRS[dir], 0), 0])
			elif kind == "roof":
				out.append([key(c, 0), 0])
				for d in 4:
					out.append([edge_key(c - up, d), 0])
					if Pieces.role(kind_in(key(c + Pieces.DIRS[d], 1))) == "roof":
						out.append([key(c + Pieces.DIRS[d], 1), FLOOR_REACH])
			else:
				out.append([key(c, 0), 0])
				out.append([key(c + up, 0), 0])
				for d in 4:
					out.append([edge_key(c, d), 0])
					if is_room(c + Pieces.DIRS[d]):
						out.append([key(c + Pieces.DIRS[d], 1), POD_REACH])
				for v: Vector3i in [up, -up]:
					if is_room(c + v):
						out.append([key(c + v, 1), 0])
		_:
			var other := c + (Vector3i(1, 0, 0) if k.w == 2 else Vector3i(0, 0, 1))
			for side: Vector3i in [c, other]:
				out.append([key(side, 0), 0])
				out.append([key(side + up, 0), 0])
				if Pieces.role(kind_in(key(side + up, 1))) == "roof":
					out.append([key(side + up, 1), 0])
				if is_room(side):
					out.append([key(side, 1), 0])
			out.append([key(c + up, k.w), 0])
			out.append([key(c - up, k.w), 0])
	return out


func _limit(k: Vector4i) -> int:
	return POD_LIMIT if k.y < 0 else FLOOR_LIMIT


func _grounded(k: Vector4i, kind: String) -> bool:
	if slots.get(k, 0) == PIER:
		return true
	kind = Pieces.role(kind)
	if k.w > 1 or kind == "roof" or ShipDock.on_surface(kind):
		return false
	if kind == "dug":
		return true
	var at := Pieces.center(Vector3i(k.x, k.y, k.z))
	var drop := at.y - world.ground_at(at + Vector3(0, 0.6, 0))
	if kind == "stairs":
		return drop < 1.2
	return drop <= (MAX_POD_LEG if kind == "pod" else MAX_LEG)       # any room of glass has the role of a pod


## Works out how far every piece is from solid ground.
func _measure(without: Array[Vector4i] = []) -> Dictionary:
	var hops := {}
	var todo: Array = []
	for k: Vector4i in slots:
		if k not in without and _grounded(k, kind_in(k)):
			hops[k] = 0
			todo.append(k)
	var i := 0
	while i < todo.size():
		var k: Vector4i = todo[i]
		i += 1
		for link: Array in _links(k):
			var n: Vector4i = link[0]
			if not slots.has(n) or n in without:
				continue
			var h: int = hops[k] + link[1]
			if h <= _limit(n) and h < hops.get(n, 99):
				hops[n] = h
				todo.append(n)
	if without.is_empty():
		strength = hops
	return hops


## The highest ground under a cell. In caves one corner may poke into the wall.
func _ground_max(at: Vector3, r: float) -> float:
	var mid := world.ground_at(at + Vector3(0, 1.0, 0))
	var corners: Array[float] = []
	for x: float in [-r, r]:
		for z: float in [-r, r]:
			corners.append(world.ground_at(at + Vector3(x, 1.0, z)))
	corners.sort()
	var caved := world.caves.is_inside(at + Vector3(0, 1.0, 0))
	return maxf(mid, corners[2 if caved else 3])


## Why a piece can't go here, or "" if it can.
func why_not(kind: String, c: Vector3i, dir: int, pos := Vector3.ZERO, yaw := 0.0) -> String:
	if kind == "power_cable":
		return "Hang the cable between two posts or boxes"
	if kind == TidyData.LINE:
		return "Hang the line between two glowing ends"
	if kind == FairyLights.KIND:
		return "Hang the lights from one point to another"
	if kind in PowerLooks.NEW and not Power.available():
		return "This world has no spark grid"
	if not world.finds.knows_plan(kind):
		return "Find its plan in a buried chest"
	if not world.neighbours.knows(kind):
		return "A neighbour can teach you this piece"
	if not world.isles.knows_plan(kind):
		return world.isles.need_plan(kind)
	var earns := world.cafe.need_shells(kind)
	if earns.is_empty() and kind == CafeData.SIGN:
		earns = world.cafe.elsewhere(kind)       # at sea, on the Willow
	if not earns.is_empty():
		return earns
	var idea := Ideas.for_piece(kind)
	if not Ideas.has(idea):
		return Ideas.price_text(idea)
	if pieces.size() >= MAX_PIECES:
		return "This base is as big as it gets"
	if kind == DeliveryData.CRATE and not world.delivery.why_not(kind).is_empty():
		return world.delivery.why_not(kind)
	if not world.island_cable.why_not(kind).is_empty():
		return world.island_cable.why_not(kind)
	var field_why := world.fields.why_not(kind, pos, yaw) if kind in FieldData.KINDS else ""
	if not field_why.is_empty():
		return field_why
	var shop_why := world.print_shop.why_not(kind)
	if not shop_why.is_empty():
		return shop_why
	if kind == ClawData.KIND and world.claw.why_not(kind):
		return world.claw.why_not(kind)
	var asleep := world.nights.in_the_way(kind, c, pos)
	if not asleep.is_empty():
		return asleep
	if kind in LittleCare.KINDS:
		return world.little.why_not(kind, pos, yaw)
	var info: Dictionary = Pieces.LIST[kind]
	if ShipDock.is_dock(kind) and not Shipyard.supported():
		return "Ships need a newer host"
	if Trees.SECONDS.has(kind):
		return Trees.why_not(self, pos)
	if kind in RacePieces.FLOATS:
		return RacePieces.why_not(self, kind, pos, yaw)
	if kind in RacePieces.RIBBONS:
		return RacePieces.why_ribbon(self, kind, pos, yaw)
	if DeckSets.LIST.has(kind):
		return deck.why_set(kind, pos, yaw, deck.way)
	if info.slot == "free":
		return _why_not_free(kind, pos, yaw)
	if c.y > TOP_LEVEL:
		return "Too high"
	if c.y < DEEPEST:
		return "Too deep"
	if ReefHome.is_room(kind):
		var why := ReefRooms.why_not(self, kind, c)
		if why.is_empty() and ReefRooms.door_side(self, kind, c, dir) == ReefRooms.NO_ROOM:
			why = "No side is free for the sea door"
		if not why.is_empty():
			return why
	var k := slot_key(kind, c, dir)
	if slots.has(k):
		return "Something is already there"
	var deck_why := deck.why_site(kind, c, dir)
	if not deck_why.is_empty():
		return deck_why
	if CafeLoft.blocks(self, kind, c, dir):
		return "The balcony is in the way"
	var at := Pieces.center(c)
	if ShipDock.is_dock(kind):
		var why := _dock_site(kind, c, dir)
		if not why.is_empty():
			return why
	var role := Pieces.role(kind)
	if role in ["floor", "hatch"] and ShipDock.on_surface(kind_in(key(c, 1))):
		return "Leave the water in the dock open"
	var old_one := world.crumpet.why_not_build(at) if world != null else ""
	if not old_one.is_empty():
		return old_one
	if c.y == 0 and HouseboatDock.claimed(self, c) or CocoDock.claimed(self, c):
		return "Leave the water in the dock open"
	var flat := Vector2(at.x, at.z)
	if flat.distance_to(Vector2(Scenery.SHOP.x, Scenery.SHOP.z)) < 8.0 or flat.distance_to(Vector2(Scenery.LIGHTHOUSE.x, Scenery.LIGHTHOUSE.z)) < 10.0:
		return "Too close to the %s" % ("shop" if flat.distance_to(Vector2(Scenery.SHOP.x, Scenery.SHOP.z)) < 8.0 else "lighthouse")
	var tower := Tower.in_the_way(self, _edge_mid(k) if info.slot == "edge" else at)
	if not tower.is_empty():
		return tower
	var fair := FairWheel.over_it(self, _edge_mid(k) if info.slot == "edge" else at)
	if not fair.is_empty():
		return fair
	var rock_at := _edge_mid(k) if info.slot == "edge" else at - Vector3.UP * 0.14
	var rock_size := Vector3(3.0, 0.3 if info.slot == "plane" else 2.5, 3.0)
	if info.slot == "edge":
		rock_size.x = 0.24 if k.w == 2 else 3.0
		rock_size.z = 0.24 if k.w == 3 else 3.0
	if world.isles.blocks(rock_at, rock_size):
		return "Leave room for the islander"
	if world.reef.blocks_build(rock_at, rock_size, 0.0):
		return "The rock is in the way"
	var ground := _ground_max(at, 1.2)
	var up := Vector3i(0, 1, 0)
	var wet := is_wet(at + Vector3(0, 1.2, 0)) or is_wet(at + Vector3(0, 0.2, 0))
	match info.slot:
		"plane":
			if ReefHome.TUNNEL in [rooms.get(c, ""), rooms.get(c - up, "")]:
				return "The tunnel keeps its own floor" if is_room(c) else "The tunnel is round on top. Leave the sea over it free"
			if is_room(c):
				if role == "floor" and kind != "glass_floor":
					return "This room has its own floor"
				if kind == "glass_floor" and is_dug(c):
					return "There's rock under this floor"
			elif kind_in(key(c, 1)) == ReefHome.DOME:
				return "Leave the air in the dome free"
			elif _ground_max(at, 1.45) > at.y + MAX_CUT and not is_dug(c - up):
				return "The ground is in the way"
			elif wet:
				return "Only pods work under water"
			if Pieces.role(kind_in(key(c - up, 1))) == "stairs":
				return "The stairs come up here"
			if world.harvest.covers(at, 1.9):
				return "Something is growing here"
			for p: Piece in pieces.values():
				if Garden.bed(p.kind) and absf(p.pos.x - at.x) < 2.1 and absf(p.pos.z - at.z) < 2.1 and _too_low(p, at.y):
					return "The %s right under it needs air" % Pieces.LIST[p.kind].name.to_lower()
				if Trees.SECONDS.has(p.kind) and Trees.blocks_floor(p, at):
					return "A tree is in the way"
				if p.kind == ReefHome.LIFT and p.pos.y < at.y and absf(p.pos.x - at.x) < 2.4 and absf(p.pos.z - at.z) < 2.4:
					return "The bell comes up here"
		"volume":
			if kind == "dug":
				return _why_not_dug(c)
			if ReefHome.is_room(kind):
				pass                    # ReefRooms had a look above
			elif wet and (role == "roof" or c.y < -1):
				return "Only pods work under water"
			elif role == "stairs":
				if slots.has(key(c + up, 0)):
					return "No headroom for stairs"
				if ground > at.y + 2.0:
					return "The ground is in the way"
		"edge":
			var a := Vector3i(k.x, k.y, k.z)
			var b := a + (Vector3i(1, 0, 0) if k.w == 2 else Vector3i(0, 0, 1))
			var mid := _edge_mid(k)
			if kind in ReefHome.SKINS:
				var no := ReefRooms.why_skin(self, kind, k)
				if no:
					return no
			elif is_room(a) or is_room(b):
				if not side_open(a if is_room(a) else b, (0 if k.w == 2 else 1) if is_room(a) else (2 if k.w == 2 else 3)):
					return "There's solid wall here already"
			elif is_wet(mid + Vector3(0, 1.0, 0)):
				return "Only pods work under water"
			elif _ground_max(mid, 0.3) > at.y + 1.2:
				return "The ground is in the way"
	var reached := false
	for mine in slot_keys(kind, c, dir):
		if _grounded(mine, kind):
			return ""
		for link: Array in _links(mine, kind, dir):
			if strength.has(link[0]):
				reached = true
				if strength[link[0]] + link[1] <= (POD_LIMIT if c.y < 0 else FLOOR_LIMIT):
					return ""
	if reached:
		return "Too far from its support"
	if ReefHome.is_room(kind):
		return "Too high over the sea floor"
	return {"plane": "Too high off the ground", "volume": "Needs something to hold it up", "edge": "Walls stand on floors"}[info.slot]


func _dock_site(kind: String, c: Vector3i, dir: int) -> String:
	if kind == BalloonStage.KIND:
		return BalloonStage.why_not(self, c, dir)
	var at := Pieces.center(c)
	if Vector2(at.x, at.z).length() > SeaMap.EDGE - 3.0:
		return "Too far out to build a dock"
	if ShipDock.on_surface(kind):
		if c.y != 0 or slots.has(key(c, 0)):
			return "Put it on the water, right beside the pier or a floor"
		var behind := c + Pieces.DIRS[dir]
		if Pieces.role(kind_in(key(behind, 0))) != "floor":
			return "Put it right beside a floor or the pier"
		if _ground_max(at, 0.97) > -0.88:
			return "The water is too shallow here"
		var out := at - Vector3(Pieces.DIRS[dir]) * Pieces.CELL
		if _ground_max(out, 0.97) > -0.7 or slots.has(key(c - Pieces.DIRS[dir], 0)):
			return "Leave open water in front, for the way in"
		if kind == ShipDock.HOUSEBOAT:
			return HouseboatDock.why_not(self, c, dir)
		if kind == ShipDock.COCONUT:
			return CocoDock.why_not(self, c, dir)
	else:
		if not is_pod(c) or is_room(c + Vector3i.DOWN):
			return "Build it in a pod or a dome with open water below"
		if _ground_max(at - Vector3.UP * 2.0, 0.95) > at.y - 2.83:
			return "Leave more room under the pod"
		if _still_water(at - Vector3.UP * 0.8) < at.y - 0.50:
			return "The pool needs water underneath"
	return ""


## A room can be cut where there's rock to cut, next to a place you can dig from.
func _why_not_dug(c: Vector3i) -> String:
	var at := Pieces.center(c)
	if slots.has(key(c, 0)) and kind_in(key(c, 0)) != "hatch":
		return "Something is already there"
	var rock := 0
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			for y: float in [0.4, 1.4]:
				rock += int(world.is_rock(at + Vector3(x, y, z)))
	if rock < 6:
		return "Nothing to dig here"
	var up := Vector3i(0, 1, 0)
	if is_room(c + up) or is_room(c - up) or has_hatch(c + up):
		return ""
	for d in 4:
		if is_room(c + Pieces.DIRS[d]) or beyond(c, d) == "open":
			return ""
	return "Dig from a hatch, a room, a cave or a hillside"


static func _edge_mid(k: Vector4i) -> Vector3:
	var at := Pieces.center(Vector3i(k.x, k.y, k.z))
	return at + (Vector3(1.5, 0, 0) if k.w == 2 else Vector3(0, 0, 1.5))


static func is_store(kind: String) -> bool:
	return Pieces.LIST[kind].get("store", false)


## How many stacks a chest, an icebox or a fridge holds.
static func room_in(p: Piece) -> int:
	return LivelyData.FRIDGE_SLOTS if p != null and p.kind == LivelyData.FRIDGE else CHEST_SLOTS


static func is_machine(kind: String) -> bool:
	return Pieces.LIST[kind].get("station", false) and kind != "workbench"


## Why a machine isn't running, or "".
func idle(p: Piece) -> String:
	if unpowered.has(p.id):
		return "No power. Build a wind turbine close by"
	if Power.available() and Pieces.LIST[p.kind].get("power", false) and Power.KINDS.has(p.kind) and power.speed(p) <= 0.0:
		return "Work nearby by hand or give it sparks"
	if Pieces.LIST[p.kind].get("sun", false):
		if not under_sky(p.pos):
			return "Needs open sky over it"
		if Clock.sun() < 0.06:
			return "Waiting for the sun"
	return ""


func under_sky(at: Vector3) -> bool:
	if world.cover_at(at + Vector3(0, 1.0, 0)) > 0.2:
		return false
	var c := Pieces.cell_of(at + Vector3(0, 0.2, 0))
	for l in range(1, 6):
		var room_kind := kind_in(Vector4i(c.x, c.y + l, c.z, 1))
		if slots.has(Vector4i(c.x, c.y + l, c.z, 0)) or room_kind not in ["", "skylight"]:
			return false
	return true


## Footprint and height. Most pieces have one size; aquariums and castles don't.
static func size_of(kind: String, d: Dictionary) -> Vector3:
	if kind == "aquarium" and d.has("w"):
		return Vector3(d.w + 0.1, Cute.STAND + d.h, d.d + 0.1)
	if kind == "deck_rug":
		return DeckData.size_of(kind, d)
	if kind == "castle" and d.has("bits") and not d.bits.is_empty():
		var far := Vector3i.ONE
		for c: Vector3i in d.bits:
			far = far.max(Vector3i(absi(c.x) * 2 + 1, c.y + 1, absi(c.z) * 2 + 1))
		return Vector3(far) * Cute.BIT
	return Pieces.LIST[kind].size


static func top_of(p: Piece) -> float:
	var info: Dictionary = Pieces.LIST[p.kind]
	var at := _edge_mid(slot_key(p.kind, p.cell, p.dir)) if info.slot == "edge" else p.pos
	return at.y + float(info.top) if info.has("top") else at.y + size_of(p.kind, p.data).y * 0.97


## Is this spot on top of that piece of furniture?
func _holds(p: Piece, at: Vector3) -> bool:
	var info: Dictionary = Pieces.LIST[p.kind]
	if p.kind == "trophy_shelf":
		return RacePieces.holds(p, at)
	if info.has("top"):
		var holds := RoomFurniture.holds(p, at) if p.kind == "cushion_table" else Homely.holds(p, at)
		return absf(top_of(p) - at.y) <= 0.25 and holds
	if info.slot != "free" or info.get("small", false) or info.get("flat", false) or p.kind in Homely.NEW:
		return false
	if absf(top_of(p) - at.y) > 0.25:
		return false
	var d := (at - p.pos).rotated(Vector3.UP, -p.yaw)
	var size := size_of(p.kind, p.data)
	return absf(d.x) < size.x * 0.5 and absf(d.z) < size.z * 0.5


## The furniture under a small thing, if it stands on some.
func table_at(at: Vector3) -> Piece:
	for p: Piece in pieces.values():
		if _holds(p, at):
			return p
	return null


func _why_not_free(kind: String, pos: Vector3, yaw: float, size := Vector3.ZERO, me_id := 0) -> String:
	if RoomFurniture.mounted(kind):
		return RoomFurniture.placement(self, kind, pos, yaw)
	if kind == "wax_lily":
		return AnimalHome.surface_reason(self, pos, me_id)
	var grand: Variant = GrandLooks.why_not(self, kind, pos)
	if grand != null:
		return grand
	var fair: Variant = FairWheel.why_not(self, kind, pos, yaw, me_id)      # src/fair
	if fair != null:
		return fair
	var hung: Variant = NightCards.why_not(self, kind, pos, yaw)
	if hung != null:
		return hung
	var spring: Variant = SeaPower.why_not(self, kind, pos, yaw)      # null leaves it to the rules below
	if spring != null:
		return spring
	var across := CompanyLooks.why_not(kind, pos, yaw)
	if across:
		return across
	if kind == CafeLoft.KIND:
		return CafeLoft.why_not(self, pos, yaw)
	var info: Dictionary = Pieces.LIST[kind]
	if size == Vector3.ZERO:
		size = info.size
	if TidyData.PIECES.has(kind):
		var tidy_why := TidyHands.why_not(self, kind, pos)
		if tidy_why:
			return tidy_why
	if Garden.bed(kind) and kind not in [Greenhouse.KIND, GrowShelf.KIND, SeaCrops.BED]:
		var here := Pieces.cell_of(pos)
		for l in range(0, 2):
			var over := piece_in(key(here + Vector3i(0, l, 0), 0))
			var high := Pieces.level_y(here.y + l)
			if over != null and high > pos.y + 0.2 and high - 0.16 < pos.y + Garden.SOIL + PLANTS:
				return "The floor above is too low for plants"
	if info.get("small", false):
		var table := table_at(pos)
		if kind == "chopping_board":
			if is_wet(pos + Vector3.UP * 0.12):
				return "The board has to stay dry"
			if table == null or not KitchenRules.surface_fits(self, table, pos, yaw):
				return "Put the board on a table or counter"
		if kind in Baking.ON_TABLE and (table == null or is_wet(pos + Vector3.UP * 0.12) or not KitchenRules.surface_fits(self, table, pos, yaw)):
			return "Put it on a dry table or counter"
		if table != null:
			if table.kind in LivelyData.RAILS:
				return "The train needs that place"
			if KitchenRules.clashes(self, table, kind, pos, yaw):
				return "Leave room around the board and plates"
			for p: Piece in pieces.values():
				if Pieces.LIST[p.kind].get("small", false) and p.pos.distance_to(pos) < 0.28:
					return "The %s is in the way" % Pieces.LIST[p.kind].name.to_lower()
			return ""
	var wet := is_wet(pos + Vector3(0, 0.6, 0))
	if kind == "water_filter" and not Waterworks.sea_intake(world, pos):
		return "Needs sea water below its intake"
	if kind == "castle":
		return "Too wet for sand castles" if is_wet(pos + Vector3(0, 0.1, 0)) else ""
	if info.get("dry", false) and wet:
		return "Has to stay dry"
	if info.get("wet", false) and (not wet or not is_wet(pos + Vector3(0, 2.0, 0))):
		return "Goes in deeper water"
	if Vector2(pos.x, pos.z).distance_to(Vector2(Scenery.SHOP.x, Scenery.SHOP.z)) < 5.0:
		return "Too close to the shop"
	var reef_why := ReefFittings.why_free(self, kind, pos)
	if reef_why:
		return reef_why
	if absf(pos.y - _surface_under(pos)) > 0.35:
		return "Needs a flat place to stand"
	if world.isles.blocks(pos, size):
		return "Leave room for the islander"
	if world.reef.blocks_build(pos, size, yaw):
		return "The rock is in the way"
	var loft := CafeLoft.holding(self, pos)
	if loft != null:
		var loft_why := CafeLoft.why_on(self, loft, pos, yaw, size)
		if loft_why:
			return loft_why
	var half := size * 0.5
	var turn := Basis(Vector3.UP, yaw)
	var c := Pieces.cell_of(pos + Vector3(0, 0.2, 0))
	for corner: Vector3 in [Vector3(-1, 0, -1), Vector3(1, 0, -1), Vector3(-1, 0, 1), Vector3(1, 0, 1)]:
		var p := pos + turn * (corner * Vector3(half.x, 0, half.z) * 0.92)
		var d := Pieces.cell_of(p + Vector3(0, 0.2, 0)) - c
		if d == Vector3i.ZERO:
			continue
		for dir in 4:
			if (Pieces.DIRS[dir].x != 0 and Pieces.DIRS[dir].x == d.x) or (Pieces.DIRS[dir].z != 0 and Pieces.DIRS[dir].z == d.z):
				if slots.has(edge_key(c, dir)) or is_room(c) and not side_open(c, dir):
					return "A wall is in the way"
		if not _floor_here(p, pos.y):
			return "Hangs over the edge"
	for p: Piece in pieces.values():
		if p.id == me_id or Pieces.LIST[p.kind].slot != "free" or absf(p.pos.y - pos.y) > 1.5:
			continue
		if p.kind == CafeLoft.KIND:
			if CafeLoft.touches(p.pos, p.yaw, kind, pos, yaw, size):
				return "The balcony is in the way"
			continue
		# Rugs go under things; small things stand on them.
		if Pieces.LIST[p.kind].get("flat", false) != info.get("flat", false):
			continue
		if Pieces.LIST[p.kind].get("small", false) and table_at(p.pos) != null:
			continue
		if SeaPower.hangs_over(p.kind, size.y) or Goods.roomy(kind, p.kind) or p.kind == GrandData.CHANDELIER or GrandLooks.apart(kind, pos, yaw, half, p):
			continue                   # a dial on the wall over a table
		if _overlap(pos, yaw, half, p.pos, p.yaw, size_of(p.kind, p.data) * 0.5) and not DeckLife.under_sail(kind, pos, yaw, half, p):
			return "The %s is in the way" % Pieces.LIST[p.kind].name.to_lower()
	if Pieces.role(kind_in(key(c, 1))) == "stairs":
		return "The stairs are in the way"
	if world.harvest.covers(pos, maxf(half.x, half.z)):
		return "Something is growing here"
	if not ReefRooms.inside(self, pos, yaw, half):
		return "Keep it clear of the glass"
	return ""


## Do two turned rectangles on the floor touch?
static func _overlap(a: Vector3, ya: float, ha: Vector3, b: Vector3, yb: float, hb: Vector3) -> bool:
	var axes: Array[Vector3] = [Basis(Vector3.UP, ya).x, Basis(Vector3.UP, ya).z, Basis(Vector3.UP, yb).x, Basis(Vector3.UP, yb).z]
	var gap := b - a
	gap.y = 0.0
	for axis in axes:
		var ra := absf(axes[0].dot(axis)) * ha.x + absf(axes[1].dot(axis)) * ha.z
		var rb := absf(axes[2].dot(axis)) * hb.x + absf(axes[3].dot(axis)) * hb.z
		if absf(gap.dot(axis)) >= (ra + rb) * 0.97:
			return false
	return true


## Height of the floor or ground right under a point.
func _surface_under(p: Vector3) -> float:
	var loft := CafeLoft.floor_at(self, p)
	if loft < INF:
		return loft
	var c := Pieces.cell_of(p + Vector3(0, 0.35, 0))
	if is_room(c):
		return Pieces.level_y(c.y)
	if slots.has(key(c, 0)):
		var walk := piece_in(key(c, 0))
		if walk == null or walk.kind != "walkway" or not DeckSkin.beside_planks(walk, p):
			return Pieces.level_y(c.y)
	return world.ground_at(p + Vector3(0, 0.6, 0))


func _floor_here(p: Vector3, y: float) -> bool:
	return absf(_surface_under(Vector3(p.x, y, p.z)) - y) < 0.5


## Is there a building over this spot? Keeps trees from growing through floors.
func covers(at: Vector3, r: float) -> bool:
	for x: float in [-r, r]:
		for z: float in [-r, r]:
			var c := Pieces.cell_of(at + Vector3(x, 0, z))
			for l in range(c.y - 1, c.y + 3):
				if slots.has(Vector4i(c.x, l, c.z, 0)) or slots.has(Vector4i(c.x, l, c.z, 1)):
					return true
	for p: Piece in pieces.values():
		if Trees.SECONDS.has(p.kind):
			if Trees.near(p.pos, at, r):
				return true
		elif Pieces.LIST[p.kind].slot == "free" and p.pos.distance_to(at) < r + 0.6:
			return true
	return false


## Why this can't be taken down, or "".
## How far the ground around a floor stands above it.
func sinks(c: Vector3i) -> float:
	return 0.0 if is_dug(c - Vector3i(0, 1, 0)) or is_room(c) else _ground_max(Pieces.center(c), 1.2) - Pieces.center(c).y


func why_keep(id: int) -> String:
	var p: Piece = pieces.get(id)
	if p == null:
		return "It's already gone"
	if ReefHome.is_room(p.kind):                  # the sea would come in over whoever is in there
		for who: Player in world.players.values():
			if Pieces.cell_of(who.global_position + Vector3.UP * 0.2) in ReefRooms.cells(p.kind, p.cell):
				return "You're standing in it" if who == world.me else "%s is standing in it" % Net.name_of(who.id)
	var kitchen_why := KitchenRules.guarded(p)
	if not kitchen_why.is_empty():
		return kitchen_why
	if GiftThings.has(p.kind) and GiftThings.why_keep(p.kind, p.data):
		return GiftThings.why_keep(p.kind, p.data)
	if Trees.SECONDS.has(p.kind) and Trees.stage(p) == 3 and not Orchard.is_tree(p.kind):
		return "Use an axe"
	if is_store(p.kind) and not p.data.get("items", {}).is_empty():
		return "Empty it first"
	if not DeliveryData.why_keep(p).is_empty():
		return DeliveryData.why_keep(p)
	if p.kind == CafeData.PASS and not CafePass.empty(p):
		return "Clear the plates off the pass first"
	if p.kind in LivelyData.KINDS and Lively.why_keep(p):
		return Lively.why_keep(p)
	if p.kind in FieldData.KINDS and Fields.why_keep(world, p):
		return Fields.why_keep(world, p)
	if p.kind in FairData.KINDS and Fair.why_keep(p):
		return Fair.why_keep(p)
	if CafeBelt.loaded(p):
		return "Take the plates out of the nutshells first"
	if p.kind == FarmStand.KIND and (FarmStand.held(p) > 0 or not p.data.get("tin", {}).is_empty()):
		return "Empty the baskets and the tin first"
	if p.data.has("wants") and is_machine(p.kind) and not p.data.get("queue", []).is_empty():
		return "It keeps making things. Switch that off first"
	if not p.data.get("out", {}).is_empty() or not p.data.get("queue", []).is_empty():
		return "Empty it first"
	if p.kind in ["trap", TidyData.BARREL] and not p.data.get("fish", []).is_empty():
		return "Empty it first"
	if p.kind == "aquarium" and not p.data.get("fish", []).is_empty():
		return "Take the fish out first"
	if p.kind == SeaAnimals.PEN and not p.data.get("fish", []).is_empty():
		return "Take the fish out first: X with empty paws"
	if p.kind in ["tank", "trophy"] and p.data.get("species", -1) >= 0:
		return "Take the fish out first"
	if p.kind == Keepsakes.KIND and Keepsakes.count(p.data) > 0:
		return "Take the keepsakes off first"
	if p.kind == CafeLoft.KIND:
		return CafeLoft.why_keep(self, p)
	var info: Dictionary = Pieces.LIST[p.kind]
	if info.has("top") or info.slot == "free" and not info.get("small", false):
		for f: Piece in pieces.values():
			if Pieces.LIST[f.kind].get("small", false) and f.id != id and _holds(p, f.pos):
				return "The %s is standing on it" % Pieces.LIST[f.kind].name.to_lower()
	if info.slot == "free":
		return ""
	for f: Piece in pieces.values():
		if f.data.get("mounted_on") == id:
			return "Take down the %s first" % Pieces.LIST[f.kind].name.to_lower()
	var held := GrandLooks.holds(self, p)
	if held.is_empty():
		held = FairWheel.stands_on(self, p)
	if not held.is_empty():
		return held
	var k := slot_key(p.kind, p.cell, p.dir)
	var cells := ReefRooms.cells(p.kind, p.cell)
	if Pieces.role(p.kind) == "wall":
		for f: Piece in pieces.values():
			if f.data.get("race_wall", 0) == id:
				return "Take the ribbon down first"
	if k.w <= 1 and (k.w == 0 or is_room(p.cell)):
		for f: Piece in pieces.values():
			if Pieces.LIST[f.kind].slot == "free":
				var c := Pieces.cell_of(f.pos + Vector3(0, 0.2, 0))
				if c in cells and absf(f.pos.y - Pieces.level_y(c.y)) < 0.2 or DeckLife.lies_on(f, p.cell):
					return "The %s is standing on it" % Pieces.LIST[f.kind].name.to_lower()
	if is_room(p.cell) and k.w == 1:
		for c in cells:
			var floor_piece := piece_in(key(c, 0))
			if floor_piece != null and is_room(c):
				return "Take out the %s first" % Pieces.LIST[floor_piece.kind].name.to_lower()
	var mine := slot_keys(p.kind, p.cell, p.dir)
	if ReefHome.is_room(p.kind):
		for door in ReefRooms.doors_in_the_way(self, p.kind, p.cell):
			mine.append(slot_key(door.kind, door.cell, door.dir))        # they go along
	var left := _measure(mine)
	for other: Vector4i in slots:
		if not left.has(other) and other not in mine and strength.has(other):        # what hung in the air before isn't held by this
			return "It holds something up"
	return ""


# ------------------------------------------------------------------ water and air

func has_hatch(c: Vector3i) -> bool:
	return kind_in(key(c, 0)) in ["hatch", ShipDock.POOL]


## How high the water stands at a point. Inside a pod there is none, and under an
## open pod hatch it stops just below the floor: that's the moon pool.
func water_level(p: Vector3) -> float:
	var c := Pieces.cell_of(p)
	if in_air(c, p):
		return DRY
	if not CocoHull.afloat.is_empty() and CocoHull.dry(p):
		return DRY                      # inside the Coconut, wherever it is
	var line := world.caves.air_line(p)
	var sea := Ocean.height(p.x, p.z) if is_nan(line) else line
	var up := c + Vector3i(0, 1, 0)
	if is_room(up) and has_hatch(up):
		return minf(sea, Pieces.level_y(up.y) - 0.25)
	if not CocoHull.afloat.is_empty():
		return minf(sea, CocoPool.top(p))        # in the hole under the Coconut's pool
	return sea


func is_wet(p: Vector3) -> bool:
	return p.y < water_level(p)


## Inside a room? A dome is round, so in its cells it depends on the spot.
func in_air(c: Vector3i, p: Vector3) -> bool:
	if rooms.has(c):
		return rooms[c] != ReefHome.DOME or ReefRooms.holds(self, c, p)
	return reef.lofts.has(c) and ReefRooms.holds(self, c, p)


## The middle of the hatch if this point is in or over an open pool.
func pool_at(p: Vector3) -> Variant:
	var c := Pieces.cell_of(p)
	for k: Vector3i in [c, c + Vector3i(0, 1, 0)]:
		if has_hatch(k) and is_room(k):
			var at := Pieces.center(k)
			var flat := Vector2(p.x - at.x, p.z - at.z)
			var round_pool := kind_in(key(k, 0)) == ShipDock.POOL
			if (round_pool and flat.length_squared() < ShipDock.RADIUS * ShipDock.RADIUS) or (not round_pool and maxf(absf(flat.x), absf(flat.y)) < Pieces.HOLE):
				return at - Vector3(0, 0.25, 0)
	return CocoPool.at(p) if not CocoHull.afloat.is_empty() else null


## Ladders hanging from hatches near a point: [spot, top, inward].
func ladders_near(p: Vector3) -> Array:
	var out: Array = []
	var c := Pieces.cell_of(p)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for dl in range(0, 2):
				var k := c + Vector3i(dx, dl, dz)
				var h := piece_in(key(k, 0))
				if h != null and h.kind == "hatch":
					var at := Pieces.center(k)
					var inward := Vector3(Pieces.DIRS[h.dir])
					out.append([Vector2(at.x + inward.x * 0.35, at.z + inward.z * 0.35), at.y, inward])
	deck.ladders_near(p, out)
	ReefRooms.ladders(self, c, out)
	return out


## Tells the shaders where not to draw the sea, the ground and the cave rock.
func _update_holes() -> void:
	if world.ocean.mat == null or world.caves.mat == null:
		return
	const SIDE := 336
	var floors := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RF)
	floors.fill(Color(-999, 0, 0))
	cleared.clear()
	var dry := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_R8)
	var doors := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_R8)
	var dug := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGBAF)
	dug.fill(Color(1e6, -1e6, 1e6, -1e6))
	var columns := {}
	for p: Piece in pieces.values():
		var role := Pieces.role(p.kind)
		if role not in ["pod", "dug", "floor", "hatch"]:
			continue
		var spot := Vector2i(p.cell.x + 168, p.cell.z + 168)
		if role in ["floor", "hatch"]:
			if is_room(p.cell):
				continue
			var y := Pieces.level_y(p.cell.y)
			var at := Pieces.center(p.cell)
			if absf(world.terrain.height(at.x, at.z) - y) < 2.5:
				floors.set_pixelv(spot, Color(y, 0, 0))
			if not world.caves.is_inside(at + Vector3(0, 1, 0)) and _ground_max(at, 1.48) > y - 0.14:
				cleared[p.cell] = true
				columns.get_or_add(spot, []).append(p.cell.y)
			continue
		if p.cell.y == -1:
			for c in ReefRooms.cells(p.kind, p.cell):
				dry.set_pixelv(Vector2i(c.x + 168, c.z + 168), Color.WHITE)
		if p.kind != "dug":
			reef.sink(p, columns, floors)
		if p.kind == "dug":
			columns.get_or_add(spot, []).append(p.cell.y)
			var bits := roundi(doors.get_pixelv(spot).r * 255.0)
			for d in 4:
				if side_open(p.cell, d):
					bits |= 1 << d
			doors.set_pixelv(spot, Color(bits / 255.0, 0, 0))
	for spot: Vector2i in columns:
		var levels: Array = columns[spot]
		levels.sort()
		# Stretches of rooms on top of each other. The texture has space for two.
		var runs: Array = []
		for l: int in levels:
			if not runs.is_empty() and runs[-1][1] == l:
				runs[-1][1] = l + 1
			else:
				runs.append([l, l + 1])
		while runs.size() > 2:
			runs[0][1] = runs[1][1]
			runs.remove_at(1)
		var c := Color(1e6, -1e6, 1e6, -1e6)
		c.r = Pieces.level_y(runs[0][0]) - 0.14
		c.g = Pieces.level_y(runs[0][1]) + 0.02
		if runs.size() > 1:
			c.b = Pieces.level_y(runs[1][0]) - 0.14
			c.a = Pieces.level_y(runs[1][1]) + 0.02
		dug.set_pixelv(spot, c)
	if _dug_map == null:
		_dry_map = ImageTexture.create_from_image(dry)
		_dug_map = ImageTexture.create_from_image(dug)
		_door_map = ImageTexture.create_from_image(doors)
		_floor_map = ImageTexture.create_from_image(floors)
	else:
		_dry_map.update(dry)
		_dug_map.update(dug)
		_door_map.update(doors)
		_floor_map.update(floors)
	world.ocean.mat.set_shader_parameter("dry", _dry_map)
	world.scenery.plants.set_shader_parameter("floors", _floor_map)
	for m: ShaderMaterial in [world.terrain.mat, world.caves.mat]:
		m.set_shader_parameter("dug", _dug_map)
		m.set_shader_parameter("doors", _door_map)
	_update_wind_rooms()
	deck.batches.settle()
	for p: Piece in pieces.values():
		if p.kind not in ["lamp", "bunting", "sign", "castle", "flower_bed", "pot", "vase", "planter", "greenhouse", FieldData.ROW, "scarecrow", "turbine", "sea_glass_chime"] and p.kind not in Homely.WIND and not Trees.SECONDS.has(p.kind):
			continue
		for child: Node in p.node.get_children():
			if child is MeshInstance3D and child.has_meta("wind") and not child.is_queued_for_deletion():
				_wind_mesh(p, child)
	for sources: Dictionary in _smoke_sources.values():
		for id: int in sources.keys():
			_smoke_emit(pieces[id], true)


# ------------------------------------------------------------------ chests as shared stock


static func store_put(items: Dictionary, add: Dictionary, capacity: int) -> Dictionary:
	var after := items.duplicate()
	for item: String in add:
		after[item] = int(after.get(item, 0)) + int(add[item])
	return after if Save.slots_used(after) <= capacity else {}


static func store_take(items: Dictionary, want: Dictionary) -> Dictionary:
	var taken := {}
	for item: String in want:
		var n := mini(int(want[item]), int(items.get(item, 0)))
		if n > 0:
			taken[item] = n
			items[item] -= n
			if items[item] <= 0:
				items.erase(item)
	return taken


static func sign_text(words: String, count: int) -> String:
	return words.strip_edges().left(count)

func chests_near(at: Vector3) -> Array:
	return pieces.values().filter(func(p: Piece) -> bool: return is_store(p.kind) and p.kind != DeliveryData.CRATE and p.pos.distance_to(at) < NEARBY)      # what's in the crate is for the boat


func stock_near(at: Vector3) -> Dictionary:
	var out := {}
	for p: Piece in chests_near(at):
		for id: String in p.data.get("items", {}):
			out[id] = out.get(id, 0) + p.data.items[id]
	return out


## Splits a cost into what comes from the pack and what from chests nearby.
## Returns [] if there isn't enough.
func split_cost(cost: Dictionary, at: Vector3) -> Array:
	var stock := stock_near(at)
	cost = Honey.settle(cost, Save.count, stock)      # any honey pays for honey
	var mine := {}
	var theirs := {}
	for id: String in cost:
		var have := mini(Save.count(id), cost[id])
		if have > 0:
			mine[id] = have
		if have < cost[id]:
			if stock.get(id, 0) < cost[id] - have:
				return []
			theirs[id] = cost[id] - have
	return [mine, theirs]


func _pull(want: Dictionary, at: Vector3) -> bool:
	var stock := stock_near(at)
	for id: String in want:
		if not Items.LIST.has(id) or stock.get(id, 0) < int(want[id]):
			return false
	for id: String in want:
		var left := int(want[id])
		for p: Piece in chests_near(at):
			var have: int = p.data.get("items", {}).get(id, 0)
			var n := mini(have, left)
			if n > 0:
				p.data.items[id] = have - n
				world.cafe.stock.board.used(p.id, id, n)
				if have == n:
					p.data.items.erase(id)
				left -= n
				_tell(p)
	return true


# ------------------------------------------------------------------ building (player side)

## Pays and asks the host. Returns a reason if we already know it won't work.
## One from the pack pays for itself: see PieceItems.
func build(kind: String, c: Vector3i, dir: int, pos: Vector3, yaw: float) -> String:
	return PieceItems.pay_with(kind, _build_now.bind(kind, c, dir, pos, yaw))


func _build_now(kind: String, c: Vector3i, dir: int, pos: Vector3, yaw: float) -> String:
	var why := why_not(kind, c, dir, pos, yaw)
	if why:
		return why
	if kind in Garden.PIECES and world.me.eye().distance_squared_to(pos) > Builder.REACH * Builder.REACH:
		return "Stand close to where you want to build"
	if AnimalHome.managed(kind):
		return animals.build(kind, pos, yaw)
	if kind == OwnSeat.KIND:
		return own_plants.set_down(pos, yaw)
	if kind == PrintLooks.KIND:
		return world.printers.set_down(pos, yaw)
	if ShipDock.is_dock(kind):
		return world.shipyard.place(kind, c, dir)
	if DeckData.PIECES.has(kind) or DeckSets.LIST.has(kind):
		return deck.build(kind, c, dir, pos, yaw)
	if kind == "dug" and Save.tool_for("pick").is_empty():
		return "Digging takes a pickaxe"
	if kind == "dug" and not Save.room_for({"stone": DUG_STONE}):
		return "Your pack is full"
	var level := c.y if Pieces.LIST[kind].slot != "free" else 0
	var pay := split_cost(price(kind, level), world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	if kind == SeaPower.POCKET:
		dir = PocketJars.set_down()        # its sparks go along with it
	elif NightCards.is_card(kind) or kind == StarCard.KIND:
		dir = NightCards.with_code(kind)
	if kind in RoomFurniture.PIECES:
		return room_requests.send(self, 0, "room_build", {"kind": kind, "pos": pos, "yaw": yaw, "from": pay[1]}, pay[0])
	if kind in RacePieces.LIBRARY:
		return world.racing.place_piece(kind, pos, yaw, pay)
	Save.take(pay[0])
	var result := rpc_id(1, &"_request_build", kind, c, dir, pos, yaw, pay[0], pay[1])
	if result != OK and SeaPower.PIECES.has(kind):
		_refund(pay[0], "Could not reach the host")
	elif result != OK and (ReefHome.PIECES.has(kind) or kind in PowerLooks.NEW or kind in Homely.NEW or kind in Garden.PIECES or Waterworks.CAPACITY.has(kind) or kind in Cookbook.PIECES or FindData.PIECES.has(kind) or DiveGear.PIECES.has(kind) or NeighbourPeople.own_piece(kind) or kind in SeaAnimals.KINDS):
		Save.give(pay[0])
		return "Could not reach the host"
	return ""


func take_down(id: int) -> String:
	var why := why_keep(id)
	if why:
		return why
	var p: Piece = pieces[id]
	if p.kind == "dug" and is_dug(Pieces.cell_of(world.me.global_position)) and Pieces.cell_of(world.me.global_position) == p.cell:
		return "You're standing in it"
	if AnimalHome.managed(p.kind):
		PieceItems.await_back(p.kind)
		return animals.take_down(p)
	if Save.room_for(PieceItems.preview(p.kind, _refund_cost(p))):
		PieceItems.await_back(p.kind, _refund_cost(p))
	elif not Save.room_for(_refund_cost(p)):            # no place for a wall, but its planks still fit
		return "Your pack is full"
	elif PieceItems.preview(p.kind, _refund_cost(p)) != _refund_cost(p):
		said.emit("No room for it in your pack, so you get what it's made of")
	_request_remove.rpc_id(1, id)
	return ""


## Makes something by hand or at a bench, right now.
func craft(recipe: int, times := 1, station := 0) -> String:
	var r: Dictionary = Items.RECIPES[recipe]
	if r.gives in FindData.KITS:
		return world.finds.craft_kit(r.gives, times)
	if r in DiveGear.RECIPES:
		return world.diving.craft(recipe, times, station)
	var why := _recipe_lock(r.gives)
	if why:
		return why
	if Items.is_gear(r.gives) and Save.tools.has(r.gives):
		return "You already have one"
	if r in RoomFinishes.RECIPES:
		return room_requests.craft(self, r, times, station) if r.at == "workbench" else "Use the sewing machine"
	var cost := {}
	for id: String in r.cost:
		cost[id] = r.cost[id] * times
	var gives := {r.gives: r.get("count", 1) * times}
	var pay := split_cost(cost, world.me.global_position)
	if pay.is_empty():
		return "Not enough materials"
	if not Save.room_for(gives):
		return "Your pack is full"
	Save.take(pay[0])
	if pay[1].is_empty():
		gave.emit(gives)
	else:
		_request_craft.rpc_id(1, gives, pay[0], pay[1])
	return ""


## Puts work in a station's queue.
func queue_up(id: int, recipe: int, times: int) -> String:
	var p: Piece = pieces.get(id)
	if p == null:
		return "It's gone"
	var room: int = QUEUE - p.data.get("queue", []).size()
	times = mini(times, room)
	if times <= 0:
		return "It can't take any more"
	var r: Dictionary = Items.RECIPES[recipe]
	var why := _recipe_lock(r.gives)
	if why:
		return why
	var one: Dictionary = r.cost
	while times > 0:
		var cost := {}
		for item: String in one:
			cost[item] = one[item] * times
		var pay := split_cost(cost, world.me.global_position)
		if not pay.is_empty():
			var caught: Array = []
			var receipt := _hold_payment(pay[0], caught)
			if Save.take(pay[0], caught):
				_send_paid_use(id, "queue", {"recipe": recipe, "times": times, "paid": pay[0], "from": pay[1]}, receipt)
				return ""
			_use_pending.erase(receipt)
		times -= 1
	return "Not enough materials"


func display_fish(id: int, what: String, fish: Dictionary) -> void:
	var n := Save.bag.find_custom(func(record: Dictionary) -> bool: return is_same(record, fish))
	if n < 0:
		return
	var receipt := _hold_payment({}, [fish])
	Save.bag.remove_at(n)
	Save.touch()
	_send_paid_use(id, what, {"species": int(fish.species), "weight": float(fish.weight)}, receipt)


func _hold_payment(items: Dictionary, caught: Array) -> int:
	var materials := items.duplicate()
	for id: String in items:
		if id.begins_with("fish:"):
			materials.erase(id)
	_use_serial += 1
	_use_pending[_use_serial] = [materials, caught]
	return _use_serial


func _send_paid_use(id: int, what: String, data: Dictionary, receipt: int) -> void:
	if not _use_pending.has(receipt):
		return
	data["receipt"] = receipt
	if rpc_id(1, &"_request_use", id, what, data) != OK:
		_use_answer(receipt, "Could not reach the host")


func return_pending_uses() -> void:
	for receipt: int in _use_pending.keys():
		_use_answer(receipt, "The session ended", false)


@rpc("authority", "reliable", "call_local")
func _use_answer(receipt: int, why: String, tell := true) -> void:
	room_requests.answered(receipt)
	var payment: Array = _use_pending.get(receipt, [])
	_use_pending.erase(receipt)
	if not why.is_empty() and not payment.is_empty():
		Save.bag.append_array(payment[1])
		Save.give(payment[0])
	if tell and not why.is_empty():
		said.emit(why)


static func _recipe_lock(item: String) -> String:
	if GearSteps.OLD_TOOLS.values().any(func(old: Array) -> bool: return old[0] == item):
		return "The shop sells this under Gear"
	var idea := Ideas.for_piece(PieceItems.kind_of(item)) if PieceItems.is_one(item) else Ideas.for_recipe(item)
	return "" if Ideas.has(idea) else Ideas.price_text(idea)


func ask(id: int, what: String, with := {}) -> void:
	if what == "empty" and not with.has("n"):
		_request_use.rpc_id(1, id, what, {"n": Save.fish_room()})
	else:
		_request_use.rpc_id(1, id, what, with)


# ------------------------------------------------------------------ requests, on the host

@rpc("any_peer", "reliable", "call_local")
func _request_build(kind: String, c: Vector3i, dir: int, pos: Vector3, yaw: float, paid: Dictionary, from: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Player = world.players.get(peer)
	if p == null or not Pieces.LIST.has(kind) or ShipDock.is_dock(kind) or not pos.is_finite() or not is_finite(yaw) or Pieces.LIST[kind].slot == "cable" or kind in RoomFurniture.PIECES:
		return
	if AnimalHome.managed(kind) or kind in [Present.KIND, FairyLights.KIND, Bundles.KIND, PrintLooks.KIND]:
		return
	if kind in RacePieces.LIBRARY or DeckData.PIECES.has(kind) or DeckSets.LIST.has(kind):
		return
	if not world.isles.island_build(peer, kind, c, pos, paid, from):
		var level := c.y if Pieces.LIST[kind].slot != "free" else 0
		if Power.paid_for(price(kind, level), paid, from):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
		return
	if FindData.PIECES.has(kind):
		if not Power.paid_for(price(kind, 0), paid, from):
			return
		if power.limited(peer, "sea finds build") or not world.finds.near(p, pos + Vector3.UP * 0.15, Builder.REACH + 0.6, -1.0):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
	if NeighbourPeople.own_piece(kind):
		if not Power.paid_for(Pieces.cost_of(kind, 0), paid, from) and not (paid.is_empty() and from.is_empty()):
			return
		if not world.isles.aimed(p, pos, Builder.REACH, -1.0, false) or power.limited(peer, "neighbour build"):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
	if TidyData.PIECES.has(kind):
		if not Power.paid_for(price(kind, 0), paid, from):
			return
		if p.frozen or p.asleep or p.eye().distance_to(pos) > Builder.REACH + 0.5 or not p.local and power.limited(peer, "tidy build", 0.18):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
	var spark_piece := kind in PowerLooks.NEW
	if Waterworks.CAPACITY.has(kind):
		if not Power.paid_for(price(kind, 0), paid, from):
			return
		if power.limited(peer, "water build") or p.eye().distance_squared_to(pos) > Builder.REACH ** 2 or p.frozen or p.asleep:
			_refund.rpc_id(peer, paid, "Move closer to build")
			return
	var cost := price(kind, c.y if Pieces.LIST[kind].slot != "free" else 0)
	var sparks := PocketJars.clean(dir) if kind == SeaPower.POCKET else 0.0
	var night_card := {}
	if NightCards.ours(kind):
		if not Power.paid_for(cost, paid, from):
			return
		if p.frozen or p.asleep or p.eye().distance_to(pos) > Builder.REACH + 0.5 or (not p.local and power.limited(peer, "night card", 0.18)):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
		night_card = NightCards.fresh(world, peer, kind, dir)
		yaw = fposmod(yaw, TAU)
	if SeaPower.PIECES.has(kind):
		if not Power.paid_for(cost, paid, from):
			_refund.rpc_id(peer, {}, "Check the materials")
			return
		var wait := sea.why_wait(peer, p, pos)
		if wait:
			_refund.rpc_id(peer, paid, wait)
			return
		c = Vector3i.ZERO
		yaw = fposmod(yaw, TAU)
	if DiveGear.PIECES.has(kind):
		if not Power.paid_for(cost, paid, from):
			return
		if power.limited(peer, "diving build") or not world.diving.near(p, pos + Vector3.UP * 0.14, Builder.REACH + 0.4):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
	if spark_piece:
		if peer != 1 and not Net.people.get(peer, {}).get("power", false):
			return
		if power.limited(peer, "power build") or p.eye().distance_squared_to(pos) > Builder.REACH * Builder.REACH or p.frozen or p.asleep:
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
		c = Vector3i.ZERO
		yaw = fposmod(yaw, TAU)
	var first_bit := Cute.clean_bit(dir) if kind == "castle" else 0
	dir = 0 if kind == "castle" else posmod(dir, 4)
	if kind in Homely.NEW:
		var slot: String = Pieces.LIST[kind].slot
		var at := pos if slot == "free" else (_edge_mid(edge_key(c, dir)) if slot == "edge" else Pieces.center(c))
		if not Power.paid_for(price(kind, 0), paid, from):
			return
		if p.eye().distance_to(at) > Builder.REACH + 1.0 or p.frozen or p.asleep:
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
		yaw = fposmod(yaw, TAU)
	if kind in Garden.PIECES:
		if not Power.paid_for(price(kind, 0), paid, from):
			return
		if (not p.local and power.limited(peer, "garden build")) or p.eye().distance_squared_to(pos) > Builder.REACH * Builder.REACH or p.frozen or p.asleep:
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
	if kind in SeaAnimals.KINDS:
		if not Power.paid_for(cost, paid, from):
			return
		if p.frozen or p.asleep or p.eye().distance_to(pos) > Builder.REACH + 0.5 or power.limited(peer, "sea build"):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
	if ReefHome.PIECES.has(kind):
		if not Power.paid_for(cost, paid, from):
			return
		var spot := pos if Pieces.LIST[kind].slot == "free" else (_edge_mid(edge_key(c, dir)) if Pieces.LIST[kind].slot == "edge" else Pieces.center(c))
		if p.frozen or p.asleep or p.eye().distance_to(spot + Vector3.UP) > Builder.REACH + 1.5 or (not p.local and power.limited(peer, "reef build", 0.12)):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
		yaw = fposmod(yaw, TAU)
	if kind == FarmStand.KIND or kind in CafeData.KINDS or CafeLoft.PIECES.has(kind) or kind in [ScoopData.BAR, CafeShow.KIND, PrintData.COUNTER, ElectricData.BAR] or kind in Goods.PIECES or kind in [PrintData.PRINTER, FieldData.SHED, FieldData.TABLE, ClawData.KIND]:
		if not Power.paid_for(cost, paid, from):
			return
		if p.frozen or p.asleep or p.eye().distance_to(pos) > Builder.REACH + 0.5:
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
		if world.trade.not_yet(world.trade.key(peer), kind):
			_refund.rpc_id(peer, paid, world.trade.not_yet(world.trade.key(peer), kind))
			return
	if kind == CableData.HOUSE:
		if not Power.paid_for(cost, paid, from):
			return
		if p.frozen or p.asleep or p.eye().distance_to(pos) > Builder.REACH + 0.5:
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
	if kind in Outings.KINDS or kind in FairData.KINDS:
		if not Power.paid_for(cost, paid, from):
			return
		if p.frozen or p.asleep or p.eye().distance_to(pos) > Builder.REACH + 0.5:
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
	if kind in Cookbook.PIECES:
		if not Power.paid_for(cost, paid, from):
			return
		if p.frozen or p.asleep or p.swimming or p.eye().distance_to(pos) > Builder.REACH or power.limited(peer, "kitchen build", 0.18):
			_refund.rpc_id(peer, paid, "Stand close to where you want to build")
			return
		yaw = fposmod(yaw, TAU)
	var why := why_not(kind, c, dir, pos, yaw)
	if why.is_empty() and not Power.paid_for(cost, paid, from):
		why = "Check the materials"
	if why.is_empty():
		var word: Variant = Net.ask_mods("on_build", [peer, kind, pos if Pieces.LIST[kind].slot == "free" else Pieces.center(c)])
		why = word if word is String else ""
	if why.is_empty() and not _pull(from, p.global_position):
		why = "Someone else just used those materials"
	if why:
		_refund.rpc_id(peer, paid, why)
		return
	var data := {}
	match kind:
		"chest", "parts_shelf": data = {"items": {}}
		"lamp", "moon_lamp", "candle", "work_light", GrandData.CHANDELIER: data = {"on": true}
		"sign": data = {"text": ""}
		"figurine": data = {"species": 0}
		"tree_palm", "tree_pine", "tree_apple", "tree_cherry", "tree_lemon": data = {"grown": 0.0}
		"trap": data = {"fish": [], "next": randf_range(FishTraps.EVERY.x, FishTraps.EVERY.y)}
		FarmStand.KIND: data = FarmStand.fresh()
		FieldData.TABLE: data = BoxData.fresh_table()
		TidyData.CRADLE: data = {"out": {}}
		CableData.HOUSE: data = CableData.fresh(Cafe.key_of(peer), Net.name_of(peer))
		TidyData.CRAB, TidyData.SNAIL, TidyData.MOLE: data = Toys.fresh()
		TidyData.BARREL: data = {"fish": []}
		Goods.SIGN, Goods.WORKSHOP, Goods.WAREHOUSE, Goods.GATE: data = world.trade.fresh_sign(peer)
		"tank", "trophy": data = {"species": -1}
		"aquarium": data = Cute.fresh_tank()
		"castle":
			data = {"bits": {Vector3i.ZERO: first_bit}}
	if Waterworks.CAPACITY.has(kind):
		data = {"water": 0}
	if is_store(kind) and data.is_empty():
		data = {"items": {}}
	if kind == SeaPower.POCKET:
		data = {"sparks": sparks}
	data.merge(night_card)
	if GiftThings.has(kind):
		data = GiftThings.fresh(world, kind, Pets.owner_token(peer))
	data["build_cost"] = cost.duplicate()
	if ReefHome.is_room(kind) or kind in ReefHome.YARD:
		data["since"] = Clock.now              # corals settle on it as it gets older
	var door := ReefRooms.NO_DOOR
	var moved: Array[Piece] = []
	if ReefHome.is_room(kind):
		door = ReefRooms.door_side(self, kind, c, dir)
		moved = ReefRooms.doors_in_the_way(self, kind, c)
		var rungs := ReefRooms.ladder_for(self, kind, c)
		if rungs > 0:
			data["ladder"] = rungs
		for p2 in moved:
			_remove.rpc(p2.id)
		for p2 in moved.slice(1):
			_give.rpc_id(peer, _refund_cost(p2))
	if kind in ["aquarium", "tank"]:
		PetTarget.mark_home(data, peer)
	world.deeds.acted(peer)
	var id := _next_id
	_next_id += 1
	if spark_piece:
		# Older guests can keep unknown pieces in snapshots. Live builds need a known kind.
		_add(id, kind, c, dir, pos, yaw, data, true)
		for other: int in multiplayer.get_peers():
			if Net.people.get(other, {}).get("power", false):
				_add.rpc_id(other, id, kind, c, dir, pos, yaw, data, true)
	else:
		_add.rpc(id, kind, c, dir, pos, yaw, data, true)
	if door >= 0:
		ReefRooms.hang_door(self, kind, c, door, moved)
	if Trees.SECONDS.has(kind):
		_count_placement(peer, "planted")
	elif kind == "castle":
		_count_placement(peer, "castle")
	if kind == "dug":
		_give.rpc_id(peer, {"stone": DUG_STONE})
	elif kind == SeaPower.POCKET:
		sea.jar_landed.rpc_id(peer)


@rpc("any_peer", "reliable", "call_local")
func _request_remove(id: int) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var p: Piece = pieces.get(id)
	if p != null and (p.kind in RoomFurniture.PIECES or p.data.has("paper0") or p.data.has("paper1")):
		if not Homely.near(world.players.get(peer), p, Builder.REACH) or power.limited(peer, "room remove", 0.12):
			_refund.rpc_id(peer, {}, "Stand close to take it down")
			return
	if p != null and AnimalHome.managed(p.kind):
		return
	if p != null and (p.kind in Homely.NEW or p.kind in Cookbook.PIECES or DeckData.PIECES.has(p.kind) or FindData.PIECES.has(p.kind) or NeighbourPeople.own_piece(p.kind)) and not Homely.near(world.players.get(peer), p, Builder.REACH):
		_refund.rpc_id(peer, {}, "Too far away")
		return
	if p != null and ReefHome.PIECES.has(p.kind):
		var who: Player = world.players.get(peer)
		if who == null or who.frozen or who.eye().distance_to(p.at() + Vector3.UP) > Builder.REACH + 4.0:
			_refund.rpc_id(peer, {}, "Too far away")
			return
	var why := why_keep(id)
	if why.is_empty() and DiveGear.PIECES.has(p.kind) and not world.diving.near(world.players.get(peer), p.pos + Vector3.UP, Builder.REACH):
		why = "Stand close to take it down"
	if why.is_empty() and p.kind in RacePieces.LIBRARY:
		if not world.racing.piece_near(peer, p.pos):
			why = "Too far away"
		elif power.limited(peer, "race remove"):
			why = "Give it a moment"
	var wired := Power.is_port(p) and power.wire_count(id) > 0
	if why.is_empty() and (p.kind in Garden.PIECES or p.kind == FarmStand.KIND or p.kind in SeaAnimals.KINDS or p.kind in CafeData.KINDS or CafeLoft.PIECES.has(p.kind) or p.kind in [ScoopData.BAR, CafeShow.KIND, PrintData.COUNTER, ElectricData.BAR] or p.kind in Goods.PIECES or p.kind in [PrintData.PRINTER, PrintLooks.KIND, FieldData.SHED, FieldData.TABLE, ClawData.KIND] or NightCards.ours(p.kind) or TidyData.PIECES.has(p.kind) or tidy.line_count(id) > 0) and not power._near(peer, p, Builder.REACH):
		why = "Too far away"
	if why.is_empty() and ((p.kind in Outings.KINDS or p.kind == CableData.HOUSE) or p.kind in FairData.KINDS) and not power._near(peer, p, Builder.REACH):
		why = "Too far away"
	if why.is_empty() and Trees.SECONDS.has(p.kind):
		var who: Player = world.players.get(peer)
		if who == null or who.global_position.distance_to(p.pos) > 9.0:
			why = "Too far away"
	if why.is_empty() and (p.kind in PowerLooks.NEW or SeaPower.PIECES.has(p.kind) or Waterworks.CAPACITY.has(p.kind) or wired) and not power._near(peer, p, Builder.REACH):
		why = "Too far away"
	if why.is_empty():
		var word: Variant = Net.ask_mods("on_take_down", [peer, p.kind])
		why = word if word is String else ""
	if why.is_empty() and wired:
		var word: Variant = Net.ask_mods("on_take_down", [peer, "power_cable"])
		why = word if word is String else ""
	if why:
		_refund.rpc_id(peer, {}, why)
		return
	if ShipDock.is_dock(p.kind):
		if not Shipyard.peer_supports(peer):
			return
		var wait := world.shipyard.take_down(p, peer)
		if not wait.is_empty():
			_refund.rpc_id(peer, {}, wait)
		return
	world.hired.chest_gone(peer, p)
	var cost := _refund_cost(p)
	var doors: Array[Piece] = []
	if ReefHome.is_room(p.kind):
		doors = ReefRooms.doors_in_the_way(self, p.kind, p.cell)
		for door in doors:
			_remove.rpc(door.id)
	_remove.rpc(id)
	for door in ReefRooms.took_down(self, p.kind, p.cell, doors):
		var back := _refund_cost(door)
		for item: String in back:
			cost[item] = cost.get(item, 0) + back[item]
	if p.kind in RacePieces.RIBBONS:
		world.racing.ribbon_back.rpc_id(peer, p.kind, p.data.get("inscription", ""))
	world.together.gifts.came_loose(id, cost)
	_give.rpc_id(peer, cost)
	if p.kind == PrintData.PRINTER:
		world.printers.pay_back(peer, p)
	if p.kind == SeaPower.POCKET:
		sea.jar_sparks.rpc_id(peer, PocketJars.clean(p.data.get("sparks")), true)


func _refund_cost(p: Piece) -> Dictionary:
	var level := p.cell.y if Pieces.LIST[p.kind].slot != "free" else 0
	if ShipDock.is_dock(p.kind):
		return price(p.kind, level)
	var cost: Dictionary = p.data.get("build_cost", Pieces.cost_of(p.kind, level)).duplicate()
	if p.kind == Greenhouse.KIND or p.kind in Garden.LOOSE or p.kind == FieldData.ROW:
		Greenhouse.add_plants(p, cost)          # what grows inside comes back too
	if Power.is_port(p):
		power.add_cable_refunds(p.id, cost)
	tidy.add_line_refunds(p.id, cost)
	if p.kind == SeaPower.POT:
		ScrapPot.add_meals(p, cost)
	if p.kind in Goods.PIECES:
		GoodsWork.add_refund(p, cost)           # fruit, bare jars and finished ones
	if p.kind == PrintData.PRINTER:
		PrintWork.add_refund(p, cost)           # what's on the bed
	if BrassData.is_bench(p):
		BrassWork.add_refund(p, cost)           # what's being made by hand
	if p.kind == ClawData.KIND:
		ClawData.add_refund(p, cost)            # everything that lies in it
	if p.kind == ScoopData.BAR:
		ScoopData.add_refund(p, cost)           # what's in it comes along in glasses and cones
	if p.kind == PrintData.COUNTER:
		PrintShopData.add_refund(p, cost)       # prints on the shelf and in the box
	if p.kind in ElectricData.KINDS:
		Electric.add_refund(p, cost)            # beans, batter
	if p.kind in LivelyData.KINDS:
		Lively.add_refund(p, cost)              # corn and popcorn
	if p.kind == FieldData.TABLE:
		BoxData.add_refund(p, cost)             # what lies in the open box
	if p.kind in Outings.KINDS:
		Outings.add_refund(p, cost)             # wood that hasn't burned, ropes that hang on it
	for side in 2:
		if RoomFinishes.on_face(p, side).x > 0:
			cost["paper_roll"] = cost.get("paper_roll", 0) + 1
	return cost


@rpc("any_peer", "reliable", "call_local")
func _request_craft(gives: Dictionary, paid: Dictionary, from: Dictionary) -> void:
	if not multiplayer.is_server() or gives.has("crab_pot") or gives.has("drift_net"):
		return
	var peer := Net.sender()
	for item: String in gives:
		if item in RoomFinishes.ITEMS or item in RoomFinishes.TOOLS or DiveGear.TOOLS.has(item) or DiveGear.ITEMS.has(item):
			return
		var why := _recipe_lock(item)
		if why:
			_refund.rpc_id(peer, paid, why)
			return
	var p: Player = world.players.get(peer)
	if p == null or not _pull(from, p.global_position):
		_refund.rpc_id(peer, paid, "Someone else just used those materials")
		return
	_give.rpc_id(peer, gives)


@rpc("any_peer", "reliable", "call_local")
func _request_use(id: int, what: String, with: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var peer := Net.sender()
	var who: Player = world.players.get(peer)
	var p: Piece = pieces.get(id)
	if id < 0:
		world.shipyard.things.request(peer, id, who, what, with)
		return
	if what == "dive_craft":
		world.diving.request_craft(peer, p, who, with)
		return
	if what in RoomRequests.ACTIONS:
		room_requests.request(self, p, who, peer, what, with)
		return
	if what in Tidy.ACTIONS:                   # signs, baskets and barrels: src/tidy/tidy.gd
		tidy.request(peer, p, who, what, with)
		return
	if what.begins_with("deck_"):
		deck.request(peer, p, who, what, with)
		return
	if what in PackOrder.CHEST_ACTIONS:        # a chest's own order: src/ui/pack_order.gd
		PackOrder.arrange_chest(self, p, who, peer, with)
		return
	if p != null and (p.kind in RoomFurniture.PIECES or DeckData.PIECES.has(p.kind)):
		return
	if p != null and AnimalHome.managed(p.kind):
		return
	if what.begins_with("sea_"):
		sea.request(peer, p, who, what, with)
		return
	if Printers.handles(what):                 # the shop's printer: src/printing
		world.printers.request(peer, p, who, what, with)
		return
	if what.begins_with("trade_"):
		world.trade.request(peer, p, who, what, with)
		return
	if what.begins_with("box_"):                # farm boxes: src/field
		world.fields.boxes.request(peer, p, who, what, with)
		return
	if what.begins_with("stand_"):
		stand.request(peer, p, who, what, with)
		return
	if what == "garden":
		var serial: Variant = with.get("serial")
		if serial is int and serial > 0:
			var why := Garden.request(self, p, who, with)
			_garden_reply.rpc_id(peer, serial, why)
	if what == "bell_line":
		reef.host_ride(peer, p, who, with)
		return
	if what in ["queue", "show", "fish_in", "fish_out", "reef_feed"]:
		_use_station_or_display(peer, p, what, with)
		return
	if what == "power_toggle":
		if p != null and who != null:
			power.toggle(p, peer)
		return
	if what == "chop_tree":
		if p != null and who != null and Trees.SECONDS.has(p.kind) and who.global_position.distance_to(p.pos) <= 9.0:
			_chop_tree(p, peer, int(with.get("hits", 1)))
		return
	if p == null or who == null:
		if what == "toggle":
			return
		_refund.rpc_id(peer, with.get("paid", {}), "It's gone")
		return
	if what == "shake" and Orchard.is_tree(p.kind):
		var shook := Orchard.shake(self, p, who, peer)
		if shook:
			_refund.rpc_id(peer, {}, shook)
		return
	if Trees.SECONDS.has(p.kind) or ShipDock.is_dock(p.kind):
		return
	if p.kind in Cookbook.PIECES:
		if what != "paint" or with.get("color") is not int or not Homely.near(who, p, Hands.ARM):
			return
	if SeaPower.PIECES.has(p.kind) or p.kind in PowerLooks.NEW and what != "paint":
		return
	if p.kind in PowerLooks.NEW and not power._near(peer, p, Power.USE_REACH):
		return
	if NeighbourPeople.own_piece(p.kind):
		if what != "paint" or not with.get("color") is int or not Homely.near(who, p, Hands.ARM + 0.7):
			return
	if p.kind in Homely.NEW:
		if not Homely.near(who, p, Hands.ARM + 0.7):
			return
		if what == "paint":
			if not with.get("color", -1) is int:
				return
		elif what != "toggle" or p.kind not in ["gate", "fireplace", "wall_lantern"]:
			return
	if Waterworks.CAPACITY.has(p.kind):
		if what != "paint" or not with.get("color") is int or not power._near(peer, p, Waterworks.USE_REACH):
			return
	if p.kind in Garden.PIECES or p.kind in SeaAnimals.KINDS:
		if what != "paint" or with.get("color") is not int or not power._near(peer, p, Hands.ARM):
			return
	var d := p.data
	match what:
		"sails":                       # a wind turbine wears blades or cloth sails
			if p.kind != "turbine" or not power._near(peer, p, Hands.ARM + 1.0):
				return
			d["sails"] = not d.get("sails", false)
		"toggle":
			if p.kind not in ["door", "gate", "lamp", "moon_lamp", "candle", "work_light", "fireplace", "wall_lantern", GrandData.CHANDELIER]:
				return
			var flag := "open" if p.kind in ["door", "gate"] else "on"
			d[flag] = not d.get(flag, p.kind in ["wall_lantern", GrandData.CHANDELIER])
			if flag == "open":
				world.neighbours.door_used(p.id)
			if flag == "open" and d.open:            # away from whoever opens it, or it pins them to the wall
				d["swing_side"] = -1.0 if p.node.to_local(who.global_position).z < 0.0 else 1.0
			if p.kind == "gate":
				d["swing_at"] = Clock.now
		"collect":
			var out: Dictionary = d.get("out", {})
			var wanted: Variant = with.get("items")
			if wanted is not Dictionary:
				return
			var got := {}
			for item: Variant in wanted:
				if item is not String or int(out.get(item, 0)) <= 0:
					continue
				var n := world.diving.take_tool(peer, who, p, item, wanted[item]) if DiveGear.TOOLS.has(item) else mini(int(wanted[item]), int(out[item]))
				if n > 0:
					got[item] = n
					out[item] -= n
					if out[item] <= 0:
						out.erase(item)
			_give.rpc_id(peer, got)
		"put":         # checked, refunded if refused, and the chest keeps its places: PackOrder
			PackOrder.chest_put(self, p, who, peer, with)
		"get":
			PackOrder.chest_get(self, p, who, peer, with)
		"empty":
			var amount: Variant = with.get("n", 0)
			if p.kind != "trap" or who.global_position.distance_to(p.pos) > 6.0 or amount is not int:
				return
			var stored: Array = d.get("fish", [])
			for i in clampi(amount, 0, stored.size()):
				var f: Dictionary = stored.pop_front()
				if _tracks_character(peer):
					_progress.trapped.rpc_id(peer, f.species, f.weight)
				else:
					_give_fish.rpc_id(peer, f.species, f.weight)
		"shape":
			if p.kind != "aquarium":
				return
			var now := d.duplicate(true)
			now.shape = clampi(int(with.get("shape", d.shape)), 0, Cute.SHAPES.size() - 1)
			now.sand = clampi(int(with.get("sand", d.sand)), 0, Cute.SAND.size() - 1)
			now.w = clampf(float(with.get("w", d.w)), Cute.MIN_SIZE.x, Cute.MAX_SIZE.x)
			now.h = clampf(float(with.get("h", d.h)), Cute.MIN_SIZE.y, Cute.MAX_SIZE.y)
			now.d = clampf(float(with.get("d", d.d)), Cute.MIN_SIZE.z, Cute.MAX_SIZE.z)
			for list: Array in [["plants", Cute.PLANTS.size()], ["decor", Cute.DECOR.size()]]:
				if with.get(list[0]) is Array:
					now[list[0]] = with[list[0]].slice(0, 24).map(func(v: Variant) -> int: return clampi(int(v), 0, list[1] - 1))
			if now.w != d.w or now.h != d.h or now.d != d.d:
				var why := _why_not_free("aquarium", p.pos, p.yaw, size_of("aquarium", now), p.id)
				if why:
					_refund.rpc_id(peer, {}, why)
					_tell(p)
					return
			if now.fish.size() > Cute.room_for_fish(now):
				_refund.rpc_id(peer, {}, "Too small for all those fish")
				_tell(p)
				return
			p.data = now
		"mold", "scoop":
			if p.kind != "castle" or not with.get("at") is Vector3i:
				return
			var c: Vector3i = with.at
			if what == "scoop":
				d.bits.erase(c)
				# Shells and flags come off with what they were stuck to.
				for other: Vector3i in d.bits.keys():
					if int(d.bits[other]) % 32 in Cute.LOOSE and Cute.held_by(d.bits, other, int(d.bits[other]) / 256) < 0:
						d.bits.erase(other)
				if d.bits.is_empty():
					_remove.rpc(id)
					return
			else:
				var why := why_not_sand(d.bits, c)
				if why:
					_refund.rpc_id(peer, {}, why)
					return
				d.bits[c] = Cute.clean_bit(int(with.get("shape", 0)))
				_count_placement(peer, "castle")
		"write":
			d["text"] = sign_text(str(with.get("text", "")), 60)
		"flower":
			var id_in: String = with.get("flower", "")
			if d.get("flower", "") in Items.FLOWERS:
				_give.rpc_id(peer, {d.flower: 1})
			if id_in in Items.FLOWERS:
				d["flower"] = id_in
			else:
				d.erase("flower")
		"fish":
			d["species"] = posmod(int(with.get("species", 0)), FishDB.LIST.size())
		"sleep":
			var nap: Variant = with.get("nap", false)
			if not Bedding.is_bed(p.kind) or nap is not bool or who.eye().distance_squared_to(p.pos) > Builder.REACH * Builder.REACH:
				if nap is bool and nap:
					_wake.rpc_id(peer)
				return
			var owner := Net.name_of(peer)
			for other: Piece in pieces.values():
				if other != p and Bedding.is_bed(other.kind) and Bedding.owned(other.data, owner):
					Bedding.disown(other.data, owner)
					_tell(other)
			Bedding.claim(p, owner)
			Houseboat.forget_beds(world, owner, true)
			if nap and Clock.is_night():
				sleepers[peer] = id
				_check_sleep()
			elif nap:
				_wake.rpc_id(peer)
			else:
				_refund.rpc_id(peer, {}, "You wake up here from now on. Sleep when it's dark")
		"get_up":
			sleepers.erase(peer)
			_nodded.rpc(sleepers.size(), world.players.size())
			return
	_tell(p)


func _use_station_or_display(peer: int, p: Piece, what: String, data: Dictionary) -> void:
	var receipt: Variant = data.get("receipt", 0)
	if receipt is not int or receipt < 0:
		return
	var why := ""
	if p == null:
		why = "It's gone"
	elif not power._near(peer, p, Builder.REACH + 0.5):
		why = "Come closer"
	elif peer != 1 and power.limited(peer, what, 0.12):
		why = "Give it a moment"
	elif what == "queue":
		why = _queue_job(peer, p, data, receipt)
	elif what == "reef_feed":
		why = ReefHands.host_feed(self, p, data, receipt)
	else:
		why = _use_display(peer, p, what, data, receipt)
	if why.is_empty():
		_tell(p)
	if receipt > 0:
		_use_answer.rpc_id(peer, receipt, why)
	elif not why.is_empty():
		_refund.rpc_id(peer, {}, why)


func _queue_job(peer: int, p: Piece, data: Dictionary, receipt: int) -> String:
	var index: Variant = data.get("recipe")
	var times: Variant = data.get("times")
	var paid: Variant = data.get("paid")
	var from: Variant = data.get("from")
	if receipt <= 0 or index is not int or index < 0 or index >= Items.RECIPES.size() or times is not int or times <= 0 or times > QUEUE:
		return "Choose a recipe"
	var r: Dictionary = Items.RECIPES[index]
	if r.at != p.kind or not is_machine(p.kind) or not r.has("seconds"):
		return "That recipe is gone"
	if (r in RoomFinishes.RECIPES or r in DiveGear.RECIPES) and not room_requests.claim(peer, receipt):
		return "That job was already sent"
	var queue: Array = p.data.get("queue", [])
	if queue.size() + times > QUEUE:
		return "It can't take any more"
	var why := _recipe_lock(r.gives)
	if not why.is_empty():
		return why
	var cost := {}
	for item: String in r.cost:
		cost[item] = r.cost[item] * times
	if paid is not Dictionary or from is not Dictionary or not Power.paid_for(cost, paid, from):
		return "Check the materials"
	if not _pull(from, world.players[peer].global_position):
		return "Someone else just used those materials"
	if queue.is_empty():
		p.data["left"] = r.seconds
	for i in times:
		queue.append(StationJobs.id_of(r))
	p.data["queue"] = queue
	return ""


func _use_display(peer: int, p: Piece, what: String, data: Dictionary, receipt: int) -> String:
	var d := p.data
	if what == "fish_out":
		var id: Variant = data.get("fish_id")
		if p.kind == "aquarium" and id is int:
			for i in d.fish.size():
				var fish: Dictionary = d.fish[i]
				if fish.id == id:
					var why := PetFish.can_take(peer, p, fish)
					if not why.is_empty():
						return why
					d.fish.remove_at(i)
					_give_fish.rpc_id(peer, fish.species, fish.weight)
					return ""
		return "That fish is gone"

	var species: Variant = data.get("species")
	var weight: Variant = data.get("weight")
	if species is not int or species < -1 or species >= FishDB.LIST.size():
		return "Choose a fish"
	if species >= 0 and (receipt <= 0 or (weight is not float and weight is not int) or not is_finite(weight) or weight < 0.0 or weight > 5001.0):
		return "Choose a fish"
	if what == "fish_in":
		if p.kind != "aquarium" or species < 0:
			return "Choose a fish"
		if d.fish.size() >= Cute.room_for_fish(d):
			return "No more room in here"
		var fish := {"id": Cute.next_fish_id(d), "species": species, "weight": weight}
		PetTarget.mark_home(fish, peer)
		d.fish.append(fish)
	elif p.kind in ["tank", "trophy"]:
		if p.kind == "tank":
			if d.get("species", -1) >= 0:
				var why := PetFish.can_take(peer, p, d)
				if not why.is_empty():
					return why
			d["pet_fish_serial"] = int(d.get("pet_fish_serial", 0)) + 1
			PetFish.clear_care(d)
			if species >= 0:
				PetTarget.mark_home(d, peer)
		if d.get("species", -1) >= 0:
			_give_fish.rpc_id(peer, d.species, d.weight)
		d["species"] = species
		d["weight"] = weight if species >= 0 else 0.0
		d["who"] = Net.name_of(peer)
	else:
		return "It's gone"
	return ""


func _chop_tree(p: Piece, peer: int, hits: int) -> void:
	if Trees.stage(p) < 3 or Orchard.is_tree(p.kind):
		_request_remove(p.id)
		return
	var kind := Trees.species(p.kind)
	p.parts["hp"] = p.parts.get("hp", Harvest.KINDS[kind].hp) - clampi(hits, 1, 3)
	if p.parts.hp > 0:
		_set_data.rpc(p.id, {"tree_hit": true})
		return
	_remove.rpc(p.id)
	_give.rpc_id(peer, Harvest.loot(kind, Harvest.nuts_at(p.pos)))
	Net.ask_mods("on_harvest", [peer, kind])


func _check_sleep() -> void:
	for peer: int in sleepers.keys():
		if not world.players.has(peer):
			sleepers.erase(peer)
	_nodded.rpc(sleepers.size(), world.players.size())
	if sleepers.is_empty() or sleepers.size() < world.players.size():
		return
	if not Clock.is_night() or world.great.showing():
		wake_sleepers()
		return
	sleepers.clear()   # The clock's day signal must leave this skip to finish.
	var skipped := world.clock.sleep()
	world.harvest.skip(skipped)
	world.beds.skip(skipped)
	power.fast_forward(skipped)
	tidy.fast_forward(skipped)
	world.fields.fast_forward(skipped)
	_run(skipped, true, true)
	world.diving.fill(skipped, false)
	_wake.rpc()


func wake_sleepers() -> void:
	if sleepers.is_empty():
		return
	sleepers.clear()
	_wake.rpc()


# ------------------------------------------------------------------ machines and crops, on the host

func _physics_process(delta: float) -> void:
	if not Net.active or not multiplayer.is_server():
		return
	power.tick(delta)
	tidy.tick(delta)
	_tick_left -= delta
	if _tick_left <= 0.0:
		_tick_left += 0.5
		_run(0.5, false)
		world.diving.fill(0.5)


func _run(seconds: float, tell_all: bool, skip_grid := false) -> void:
	var growth := Rules.much("growth")
	var sprinklers: Array[Piece] = []
	var dry: Array[Piece] = []
	for p: Piece in pieces.values():
		var step: bool = not skip_grid or not Power.KINDS.get(p.kind, {}).has("speed")
		var changed := false
		if Garden.bed(p.kind) or p.kind == "compost_bin":
			changed = Garden.advance(self, p, seconds, growth)
			if p.kind == GrowShelf.KIND:
				GrowShelf.sip(self, p)
		elif p.kind == "drying_rack":
			changed = deck.dry(p, seconds)
		else:
			changed = step and _advance(p, seconds * growth)
		if changed or (tell_all and not p.data.is_empty() and not Trees.SECONDS.has(p.kind)):
			_tell(p)
		match p.kind:
			"sprinkler": sprinklers.append(p)
			"planter", "greenhouse", FieldData.ROW:
				if Garden.wants_water(p):
					dry.append(p)
	for p: Piece in sprinklers:
		_sprinkle(p, water.sprinkler_sources(p), dry)
	world.shipyard.things.grow(seconds, tell_all)


func _sprinkle(p: Piece, barrels: Array[Piece], dry: Array[Piece]) -> void:
	var sprayed := false
	for planter: Piece in dry:
		var far := p.pos.distance_to(planter.pos)
		if not Garden.wants_water(planter) or is_wet(planter.pos + Garden.WET_OFFSET) or far > SPRINKLER_FAR:
			continue
		var barrel: Piece
		var reach := SPRINKLER_PIPE
		for b: Piece in barrels:
			var distance := b.pos.distance_to(p.pos)
			if distance <= reach and Waterworks.fills(b) > 0 and (barrel == null or distance < reach or b.id < barrel.id):
				barrel = b
				reach = distance
		if barrel == null:
			return
		if far > SPRINKLER_REACH and Power.take(p.id, 0.5) < 0.49:
			continue                     # that far only on sparks
		barrel.data.water -= 1
		Garden.sprinkle(planter)
		_tell(barrel)
		_tell(planter)
		if not sprayed:
			_spray.rpc(p.id, planter.pos)
			sprayed = true


@rpc("authority", "unreliable", "call_local")
func _spray(id: int, to: Vector3) -> void:
	var p: Piece = pieces.get(id)
	if p == null or not p.parts.has("drops"):
		return
	var drops: CPUParticles3D = p.parts.drops
	var way := p.node.to_local(to)
	drops.direction = Vector3(way.x, 0.8, way.z).normalized()
	drops.restart()
	drops.emitting = true


## Moves one piece forward in time. Returns true if others need to hear about it.
func _advance(p: Piece, seconds: float) -> bool:
	var d := p.data
	if d.has("made") and BrassData.is_bench(p):                          # somebody makes something by hand on it, its queue waits: src/brass
		return BrassWork.advance(p, seconds, power.speed(p) if Power.available() else float(unpowered.is_empty() or not unpowered.has(p.id)))
	if p.kind == ClawData.KIND:
		return world.claw.advance(p)
	if is_machine(p.kind) and not d.get("queue", []).is_empty() and idle(p):
		return false
	if Orchard.is_tree(p.kind):
		return Orchard.advance(p, seconds)
	if p.kind == FarmStand.KIND:
		return stand.tick(p)
	if p.kind == SparkMill.KIND:
		return SparkMill.advance(p, seconds)
	if p.kind in ElectricData.KINDS:
		return Electric.advance(p)
	if p.kind in LivelyData.MACHINES:
		return world.cafe.lively.advance(p)
	if p.kind in FairData.KINDS:
		return world.fair.advance(p)
	if p.kind in Goods.MACHINES:
		return GoodsWork.advance(p)
	if p.kind == PrintData.PRINTER:
		return PrintWork.advance(self, p, seconds / maxf(0.01, Rules.much("growth")), Rules.much("growth"))
	if p.kind in SeaAnimals.KINDS:
		return farm.advance(p, seconds)
	if p.kind == ReefHome.FEEDER:
		return reef.eat(p, seconds / maxf(0.01, Rules.much("growth")))
	match "machine" if is_machine(p.kind) else p.kind:
		"machine":
			seconds *= power.speed(p) if Power.available() else 1.0
			var list: Array = d.get("queue", [])
			var done := false
			while not list.is_empty() and seconds > 0.0:
				var r := StationJobs.recipe_for(list[0])
				if r.is_empty():
					break
				d.get_or_add("left", r.seconds)
				var step := minf(seconds, d.left)
				d.left -= step
				seconds -= step
				if d.left <= 0.001:
					list.pop_front()
					var out: Dictionary = d.get_or_add("out", {})
					out[r.gives] = int(out.get(r.gives, 0)) + r.get("count", 1)
					if list.is_empty():
						d["left"] = 0.0
					else:
						var next := StationJobs.recipe_for(list[0])
						if next.is_empty():
							d.erase("left")
						else:
							d["left"] = next.seconds
					done = true
			return done
		"tree_palm", "tree_pine":
			var before := Trees.stage(p)
			d["grown"] = minf(1.0, d.get("grown", 0.0) + seconds / Trees.SECONDS[p.kind])
			return Trees.stage(p) != before
		"trap":
			var any := false
			d["next"] = d.get("next", 60.0) - seconds * (2.0 if reef.fed_near(p.pos) else 1.0)
			while d.next <= 0.0:
				d.next += randf_range(FishTraps.EVERY.x, FishTraps.EVERY.y)
				if d.fish.size() < TRAP_ROOM:
					var f := FishTraps.catch_one(world, p.pos)
					if not f.is_empty():
						d.fish.append(f)
						any = true
			return any
	return false


## Underground with no crystal lamp around: only glowcaps grow.
func is_dark(at: Vector3) -> bool:
	if world.cover_at(at + Vector3(0, 0.8, 0)) < 0.5:
		return false
	for p: Piece in pieces.values():
		if p.kind == "crystal_lamp" and not p.data.get("neighbour_dark", false) and p.pos.distance_to(at) < 7.0:
			return false
	return true


## Which machines are in reach of a wind turbine that still has room for them.
func _measure_power() -> void:
	water.invalidate()
	tidy.invalidate()
	world.weather.invalidate()
	unpowered.clear()
	if Power.available():
		return
	var turbines := pieces.values().filter(func(p: Piece) -> bool: return p.kind == "turbine")
	var machines := pieces.values().filter(func(p: Piece) -> bool: return Pieces.LIST[p.kind].get("power", false))
	machines.sort_custom(func(a: Piece, c: Piece) -> bool: return a.id < c.id)
	var load := {}
	for m: Piece in machines:
		var found := false
		for t: Piece in turbines:
			if not found and load.get(t.id, 0) < POWER_LOAD and t.pos.distance_to(m.pos) < POWER_REACH:
				load[t.id] = load.get(t.id, 0) + 1
				found = true
		if not found:
			unpowered[m.id] = true


## How far the beach lies above or below each ground cell of a castle. On a floor
## that isn't the beach it's always 0.
func sand_ground(pos: Vector3, yaw: float) -> Callable:
	if absf(world.terrain.height(pos.x, pos.z) - pos.y) > 0.2:
		return Callable()
	return func(c: Vector3i) -> float:
		var at := pos + (Vector3(c) * Cute.BIT).rotated(Vector3.UP, yaw)
		return clampf(world.terrain.height(at.x, at.z) - pos.y, -0.8, 0.5)


## Sand needs something under it or beside it.
static func why_not_sand(bits: Dictionary, c: Vector3i) -> String:
	if bits.has(c):
		return "There's sand there already"
	if bits.size() >= Cute.MOST_BITS:
		return "That's a big enough castle"
	if absi(c.x) > Cute.WIDE or absi(c.z) > Cute.WIDE or c.y < 0 or c.y >= Cute.TALL:
		return "Too far. Start another castle"
	return "" if Cute.held_by(bits, c, 0) >= 0 else "It would fall down"


static func stage_of(grown: float) -> int:
	return 3 if grown >= 1.0 else int(grown * 3.0)


# ------------------------------------------------------------------ host to everyone

@rpc("authority", "reliable", "call_local")
func _garden_reply(ticket: int, why: String) -> void:
	if world.me != null and world.me.hands != null:
		world.me.hands.garden.reply(ticket, why)


@rpc("authority", "unreliable", "call_local")
func _garden_pop(id: int, slot: int, stars: int) -> void:
	var p := piece_of(id)
	if p != null and Garden.bed(p.kind):
		GardenHands.pop(self, p, slot, stars)


func _tell(p: Piece) -> void:
	if p.id < 0:
		world.shipyard.things.tell(p)
		return
	_set_data.rpc(p.id, p.data.duplicate(true))


@rpc("authority", "reliable", "call_local")
func _set_data(id: int, data: Dictionary) -> void:
	var p: Piece = pieces.get(id)
	if p == null:
		return
	# A hit plays here without putting temporary hit points in the save.
	if data.get("tree_hit", false) and Trees.SECONDS.has(p.kind):
		world.harvest.strike(p.parts.tree, p.pos + Vector3.UP * Harvest.KINDS[Trees.species(p.kind)].tall, true)
		return
	if p.data.get("power_links") != data.get("power_links"):
		power.invalidate()
	var paper_changed: bool = p.data.get("paper0") != data.get("paper0") or p.data.get("paper1") != data.get("paper1")
	Present.meet(data.get("items"))
	OwnDish.meet(data)
	p.data = data
	_dress(p)
	if paper_changed:
		room_surfaces.around(self, p)
	piece_changed.emit(id)


@rpc("authority", "reliable", "call_local")
func _add(id: int, kind: String, c: Vector3i, dir: int, pos: Vector3, yaw: float, data: Dictionary, loud: bool) -> void:
	if not Pieces.LIST.has(kind) or Pieces.LIST[kind].slot == "cable":
		strangers.append([id, kind, c, dir, pos, yaw, data])
		_next_id = maxi(_next_id, id + 1)
		return
	_put(id, kind, c, dir, pos, yaw, data)
	_measure()
	_measure_power()
	power.invalidate()
	_model(pieces[id])
	reef.settle(pieces[id])
	if kind in RacePieces.FLOATS:
		world.racing.added(pieces[id])
	_refresh_around(pieces[id])
	if loud and world != null and world.hosting:
		world.neighbours.built(pieces[id])
		world.blueprint.built(pieces[id])
	if loud:
		Sfx.play_at("build", pieces[id].at(), 2.0, randf_range(0.9, 1.1), 45.0)
	if loud and DeckData.PIECES.has(kind):
		deck.batches.pop(pieces[id])
	if loud and not ShipDock.is_dock(kind):
		var n: Node3D = pieces[id].node
		n.scale = Vector3.ONE * 0.9
		n.create_tween().tween_property(n, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _put(id: int, kind: String, c: Vector3i, dir: int, pos: Vector3, yaw: float, data: Dictionary) -> void:
	var p := Piece.new()
	p.id = id
	p.kind = kind
	p.cell = c
	p.dir = dir
	p.pos = pos
	p.yaw = yaw
	p.data = data
	if Garden.bed(kind):
		Garden.prepare(p.data)
	if data.has("queue"):
		StationJobs.load_queue(data, kind)
	if kind in Goods.PIECES:
		GoodsWork.tidy(data, kind)
	if kind == FieldData.TABLE:
		BoxData.tidy(data)
	if kind == PrintData.PRINTER:
		PrintWork.tidy(data)
	if kind == CableData.HOUSE and world != null:
		world.island_cable.placed(p)
	if kind in BrassData.BENCHES:
		BrassWork.tidy(data, kind)
	if kind == ClawData.KIND:
		ClawData.tidy(data)
	if kind == "aquarium":
		Cute.identify_fish(data)
	Present.meet(data.get("items"))
	OwnDish.meet(data)
	pieces[id] = p
	_free_stale = true
	reef.placed(p)
	if DiveGear.PIECES.has(kind):
		world.diving.add_station(p)
	animals.added(p)
	farm.added(p)
	_pet_fish_views.added(p)
	_next_id = maxi(_next_id, id + 1)
	if Pieces.LIST[kind].slot != "free":
		for k in slot_keys(kind, c, dir):
			slots[k] = id
		if Pieces.role(kind) in ["pod", "dug"]:
			reef.room_added(p)
	if world != null:
		world.neighbours.layout_changed()


@rpc("authority", "reliable", "call_local")
func _remove(id: int) -> void:
	var p: Piece = pieces.get(id)
	if p == null:
		for i in strangers.size():
			if strangers[i][0] == id:
				strangers.remove_at(i)
				break
		return
	world.diving.remove_station(p)
	animals.removed(p)
	farm.removed(p)
	_pet_fish_views.removed(p)
	power.forget_piece(p)
	tidy.forget_piece(p)
	room_surfaces.forget(id)
	deck.forget(p)
	_animated.erase(id)
	_homely_effects.erase(id)
	_making.forget(id)
	kitchen.forget_piece(id)
	if Trees.SECONDS.has(p.kind) and Trees.stage(p) == 3 and not Orchard.is_tree(p.kind):
		world.harvest.topple(p.parts.tree, p.pos + Vector3.UP * Harvest.KINDS[Trees.species(p.kind)].tall, Harvest.nuts_at(p.pos) if p.kind == "tree_palm" and Trees.stage(p) == 3 else 0)
	elif p.kind != Present.KIND:               # nothing breaks when a present is opened
		Sfx.play_at("crumble", p.at(), 0.0, 1.2, 45.0)
		world.harvest.chips(p.at() + Vector3(0, 0.6, 0), Pieces.PALE, 10)
	if p.node != null:
		p.node.queue_free()
	pieces.erase(id)
	_free_stale = true
	reef.taken(p)
	if world != null:
		world.neighbours.layout_changed()
	if p.kind in RacePieces.FLOATS:
		world.racing.removed(p)
	if p.kind in ["campfire", "kiln", "fireplace"]:
		_smoke_emit(p, false)
	if Pieces.LIST[p.kind].slot != "free":
		for k in slot_keys(p.kind, p.cell, p.dir):
			slots.erase(k)
		if Pieces.role(p.kind) in ["pod", "dug"]:
			reef.room_removed(p)
		_measure()
		_refresh_around(p)
	else:
		_legs_over(p)
	_measure_power()
	piece_changed.emit(id)


@rpc("authority", "reliable", "call_local")
func _nodded(asleep: int, needed: int) -> void:
	nodded_off.emit(asleep, needed)


@rpc("authority", "reliable", "call_local")
func _wake() -> void:
	woke_up.emit()


# Host to one player

func _tracks_character(peer: int) -> bool:
	return Net.roster.get(peer, {}).get("look", {}).has("character")


func _count_placement(peer: int, what: String) -> void:
	if _tracks_character(peer):
		_progress.placed.rpc_id(peer, what)


@rpc("authority", "reliable", "call_local")
func _give(items: Dictionary) -> void:
	if not items.is_empty():
		gave.emit(items)


@rpc("authority", "reliable", "call_local")
func _give_fish(species: int, weight: float) -> void:
	Save.receive_fish(species, weight)
	gave_fish.emit(species, weight)


@rpc("authority", "reliable", "call_local")
func _refund(items: Dictionary, why: String) -> void:
	items = PieceItems.refused(items)
	Save.give(items)
	if items.has(SeaPower.POCKET):
		PocketJars.came_back()
	said.emit(why)


func put_dock(kind: String, cell: Vector3i, dir: int, guests: Array[int]) -> void:
	var id := _next_id
	_add(id, kind, cell, dir, Vector3.ZERO, 0.0, {}, true)
	for peer: int in guests:
		_add.rpc_id(peer, id, kind, cell, dir, Vector3.ZERO, 0.0, {}, true)


func remove_dock(dock: Piece, peer: int, guests: Array[int]) -> void:
	var cost := price(dock.kind, dock.cell.y)
	_remove(dock.id)
	for guest: int in guests:
		_remove.rpc_id(guest, dock.id)
	if Net.roster.has(peer):
		_give.rpc_id(peer, cost)


func send_to(peer: int) -> void:
	var state := save_state()
	if not Shipyard.peer_supports(peer):
		state = state.filter(func(row: Array) -> bool: return not ShipDock.is_dock(row[1]))
	_load.rpc_id(peer, state)
	power.send_to(peer)
	own_plants.send_to(peer)


# ------------------------------------------------------------------ saving

func save_state() -> Array:
	var out: Array = []
	for p: Piece in pieces.values():
		out.append([p.id, p.kind, p.cell, p.dir, p.pos, p.yaw, p.data])
	return out + strangers


@rpc("authority", "reliable")
func _load(list: Array) -> void:
	load_state(list)


func load_state(list: Array) -> void:
	reset()
	var has_sparks := multiplayer.is_server() or Power.available()
	for e: Array in list:
		if Pieces.LIST.has(e[1]) and Pieces.LIST[e[1]].slot != "cable" and (has_sparks or not e[1] in PowerLooks.NEW):
			_put(e[0], e[1], e[2], e[3], e[4], e[5], e[6])
		else:
			strangers.append(e)
			_next_id = maxi(_next_id, int(e[0]) + 1)
	_measure()
	_measure_power()
	for p: Piece in pieces.values():
		_model(p)
	_update_holes()
	if multiplayer.is_server():
		deck.opened()
	power.rebuild()
	tidy.invalidate()                  # hooks lean with their piece, so after the models
	world.racing.rebuild()
	world.contest.refresh_site()


# ------------------------------------------------------------------ models

func _refresh_around(p: Piece) -> void:
	if Pieces.LIST[p.kind].slot == "free":
		_legs_over(p)
		return
	var seen := {p.id: true}
	var wall: bool = Pieces.LIST[p.kind].slot == "edge"
	var wide := 2 if p.kind == ReefHome.DOME or p.kind == ReefHome.POD or wall else 1       # a hall's curves reach two pods far
	for dl in range(-1, wide + 1):
		for dx in range(-wide, wide + 1):
			for dz in range(-wide, wide + 1):
				var c := p.cell + Vector3i(dx, dl, dz)
				for s in 2:
					var n := piece_in(key(c, s))
					if n != null and not seen.has(n.id) and (Pieces.role(n.kind) in ["floor", "hatch", "roof", "pod", "dug", "stairs"] or n.kind == "landing"):
						# What's skipped isn't seen: a dome's far side comes first, its near side after it.
						if maxi(absi(dx), absi(dz)) == 2 and wall and (dl != 1 or not _on_legs(c)):
							continue            # only decks that share a post with the one this wall now carries
						if maxi(absi(dx), absi(dz)) == 2 and p.kind == ReefHome.POD and (n.kind != ReefHome.POD or dl != 0 or not reef.changed(n)):
							continue
						seen[n.id] = true
						_model(n)
	for c in ReefRooms.towers_at(self, p):
		var n := piece_in(key(c, 1))
		if n != null and not seen.has(n.id):
			seen[n.id] = true
			_model(n)
	room_surfaces.around(self, p)
	if wall:
		WallSnap.wall_changed(self, p)
	if Pieces.role(p.kind) in DeckSkin.OVER:
		DeckSkin.shade_below(self, p.cell)
	_update_holes()


func _mesh(parent: Node3D, mesh: Mesh, mat: Material = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat if mat != null else _wood
	Settings.draw_until(mi, 260.0)
	parent.add_child(mi)
	return mi


func _block(body: StaticBody3D, center: Vector3, size: Vector3, turn := Basis.IDENTITY) -> CollisionShape3D:
	var box := BoxShape3D.new()
	box.size = size
	var col := CollisionShape3D.new()
	col.shape = box
	col.transform = Transform3D(turn, center)
	body.add_child(col)
	return col


## Bigger things stay level on a slope, so they get stones under the low side.
func _footing(p: Piece, root: Node3D) -> void:
	var info: Dictionary = Pieces.LIST[p.kind]
	var size := size_of(p.kind, p.data)
	if info.get("small", false) or info.get("flat", false) or info.get("wet", false) and not SeaPower.PIECES.has(p.kind) or info.get("wall_prop", false) or p.kind == SeaPower.CAP or p.kind in ["castle", "bunting", "sign", "trophy", "tool_wall"] or Trees.SECONDS.has(p.kind) or minf(size.x, size.z) < 0.45:
		return
	if absf(world.terrain.height(p.pos.x, p.pos.z) - p.pos.y) > 0.25:
		return                      # on a floor, not on the ground
	var low := 0.0
	for x: float in [-0.5, 0.0, 0.5]:
		for z: float in [-0.5, 0.0, 0.5]:
			var at := p.pos + Vector3(x * size.x, 0, z * size.z).rotated(Vector3.UP, p.yaw)
			low = minf(low, world.terrain.height(at.x, at.z) - p.pos.y)
	if low > -0.04:
		return
	if SeaPower.PIECES.has(p.kind):
		_mesh(root, SeaLooks.footing(maxf(size.x, size.z) * 0.5, maxf(low, -1.2) - 0.12))       # round, like the pieces
		return
	# Round field stones, only where the ground falls away, each as deep as it has to be.
	var k := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(p.pos.snapped(Vector3.ONE * 0.1))
	var across := Vector2i(maxi(2, roundi(size.x / 0.34)), maxi(2, roundi(size.z / 0.34)))
	var step := Vector2(size.x / across.x, size.z / across.y)
	for i in across.x:
		for j in across.y:
			var spot := Vector3((i + 0.5 - across.x * 0.5) * step.x, 0, (j + 0.5 - across.y * 0.5) * step.y)
			spot += Vector3(rng.randf_range(-0.05, 0.05), 0, rng.randf_range(-0.05, 0.05))
			var at := p.pos + spot.rotated(Vector3.UP, p.yaw)
			var gap := maxf(world.terrain.height(at.x, at.z) - p.pos.y, -1.2)
			var wide := rng.randf_range(0.56, 0.68)
			if gap > -0.03:
				continue
			var tall := (0.10 - gap) * 0.5
			k.blob(spot + Vector3.UP * (0.004 - tall), Vector3(step.x * wide, tall, step.y * wide), Pieces.STONE.darkened(rng.randf_range(-0.16, 0.06)), 5, 9)
	if not k.verts.is_empty():
		_mesh(root, k.commit())


## Builds the model and the solid parts of a piece.
func _model(p: Piece) -> void:
	if p.node != null:
		if Pieces.role(p.kind) == "pod":
			# Swap the floor collider before a pool cradle tries to move through it.
			remove_child(p.node)
		p.node.queue_free()
	p.parts = {}
	var root := Node3D.new()
	p.node = root
	var body := StaticBody3D.new()
	body.set_meta("piece", p.id)
	root.add_child(body)
	var info: Dictionary = Pieces.LIST[p.kind]
	match info.slot:
		"free":
			root.transform = Transform3D(Basis(Vector3.UP, p.yaw), p.pos)
			if TidyData.GATHERERS.has(p.kind):
				TidyLooks.settle(self, p, root)
			elif p.kind != "wax_lily" and p.kind != LittleCare.RAFT and p.kind not in [GrandData.TOWER, GrandData.CHANDELIER, FieldData.ROW, FieldData.SHED, FairData.WHEEL] and not p.kind in RacePieces.FLOATS and not p.kind in SeaAnimals.KINDS:
				_footing(p, root)
		"edge":
			var k := slot_key(p.kind, p.cell, p.dir)
			root.transform = Transform3D(Basis(Vector3.UP, PI / 2 if k.w == 2 else 0.0), _edge_mid(k))
		_:
			root.position = Pieces.center(p.cell)
	if DiveGear.PIECES.has(p.kind):
		DiveLooks.furnish(self, p, root, body)
		add_child(root)
		_dress(p)
		return
	if DeckData.PIECES.has(p.kind):
		deck.furnish(p, root, body)
		if p.kind == "walkway":
			_legs(p, root, MAX_LEG, 0.6)
		add_child(root)
		_dress(p)
		return
	if p.kind == OwnSeat.KIND:
		OwnSeat.model(self, p, root)
		OwnSeat.solid(body)
		add_child(root)
		return
	if GiftThings.has(p.kind):
		GiftThings.furnish(self, p, root, body)
		add_child(root)
		_dress(p)
		return
	if p.kind in LittleCare.KINDS:
		LittleNest.furnish(self, p, root, body)
		add_child(root)
		world.little.dress_nests()
		return
	if GrandData.ours(p.kind):
		GrandLooks.furnish(self, p, root, body)
		add_child(root)
		_dress(p)
		return
	if p.kind in FairData.KINDS:
		world.fair.furnish(p, root, body)
		add_child(root)
		_dress(p)
		return
	if AnimalHome.managed(p.kind):
		AnimalView.furnish(self, p, root, body)
		add_child(root)
		animals.dress(p)
		return
	var up := Vector3i(0, 1, 0)
	match p.kind:
		"start_bell", "race_buoy":
			RacePieces.dress_float(p, root, body)
		"boat_dock", "boathouse", "walnut_pool", "houseboat_dock", "hazel_branch", "coconut_dock", "balloon_stage":
			ShipDock.setup(self, p, root, body)
		"tree_palm", "tree_pine", "tree_apple", "tree_cherry", "tree_lemon":
			body.set_meta("tree", true)
			p.parts["body"] = body
		"floor", "glass_floor":
			if p.kind == "glass_floor":
				Homely.furnish(self, p, root, body)
			else:
				DeckSkin.floor_piece(self, p, root)
			_block(body, Vector3(0, -0.08, 0), Vector3(3, 0.16, 3))
			if not is_room(p.cell):
				_legs(p, root, MAX_LEG)
				_banks(p, root, body)
		"hatch":
			var metal := is_pod(p.cell)
			if metal:
				_mesh(root, ReefFittings.pool_ring(), ReefLooks.solid()).basis = Pieces.dir_basis(p.dir)
			else:
				DeckSkin.hatch_piece(self, p, root)
			var rim := 1.5 - Pieces.HOLE
			for s: float in [-1.0, 1.0]:
				_block(body, Vector3(s * (Pieces.HOLE + rim * 0.5), -0.08, 0), Vector3(rim, 0.16, 3))
				_block(body, Vector3(0, -0.08, s * (Pieces.HOLE + rim * 0.5)), Vector3(Pieces.HOLE * 2, 0.16, rim))
			if not is_room(p.cell) and not is_room(p.cell - up):
				_legs(p, root, MAX_LEG)
			if not is_room(p.cell):
				_banks(p, root, body)
			if is_room(p.cell) and not is_room(p.cell - up):
				var level := _still_water(Pieces.center(p.cell) - Vector3(0, 0.6, 0))
				if level > Pieces.level_y(p.cell.y) - 0.5:
					var quad := PlaneMesh.new()
					quad.size = Vector2.ONE * (ReefShape.HOLE if metal else Pieces.HOLE) * 2.0
					var pool := _mesh(root, quad, _pool)
					pool.position.y = -0.25
					pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"wall", "window":
			DeckSkin.put(self, root, DeckSkin.wall(p.kind, root.rotation.y > 0.1))
			_block(body, Vector3(0, 1.25, 0), Vector3(3, 2.5, 0.16))
			if p.kind == "window":
				_mesh(root, Pieces.plain("window_pane"), _glass)
		"door" when ReefFittings.round_here(self, p):
			ReefFittings.round_door(self, p, root, body)
		"door":
			DeckSkin.put(self, root, DeckSkin.wall("door", root.rotation.y > 0.1))
			for s: float in [-1.0, 1.0]:
				_block(body, Vector3(s * 1.06, 1.1, 0), Vector3(0.88, 2.2, 0.16))
			_block(body, Vector3(0, 2.35, 0), Vector3(3, 0.3, 0.16))
			var hinge := StaticBody3D.new()
			hinge.set_meta("piece", p.id)
			hinge.position = Vector3(-0.62, 0, 0)
			root.add_child(hinge)
			_mesh(hinge, Pieces.plain("door_leaf"))
			_block(hinge, Vector3(0.62, 1.08, 0), Vector3(1.24, 2.16, 0.1))
			p.parts["leaf"] = hinge
			hinge.rotation.y = DOOR_WIDE * float(p.data.get("swing_side", 1.0)) if p.data.get("open", false) else 0.0
		"rail":
			DeckSkin.put(self, root, DeckSkin.rail(root.rotation.y > 0.1))
			_block(body, Vector3(0, 0.5, 0), Vector3(3, 1.0, 0.14))
		"fence":
			_mesh(root, Pieces.plain("fence"))
			_block(body, Vector3(0, 0.45, 0), Vector3(3, 0.9, 0.12))
		"arch":
			_mesh(root, Pieces.plain("arch"))
			for x: float in [-1.2, 1.2]:
				_block(body, Vector3(x, 1.1, 0), Vector3(0.2, 2.2, 0.5))
		"stairs", "ramp":
			var turn := Pieces.dir_basis(p.dir)
			var on_floor := slots.has(key(p.cell, 0))
			p.parts["paper_shape"] = 0 if on_floor else 1
			var model := p.kind if on_floor else p.kind + "_long"
			if p.kind == "stairs":
				DeckSkin.put(self, root, DeckSkin.stairs(not on_floor)).basis = turn
			else:
				_mesh(root, Pieces.plain(model)).basis = turn
			var slope := atan2(Pieces.LEVEL, Pieces.STAIR_RUN)
			var from := 0.0 if on_floor else -0.5
			var mid := (from + 1.0) * 0.5
			var center := Vector3(0, mid * Pieces.LEVEL, Pieces.STAIR_RUN - 1.5 - mid * Pieces.STAIR_RUN)
			_block(body, turn * (center - Vector3(0, 0.075, 0).rotated(Vector3.RIGHT, slope)), Vector3(2.4, 0.15, (1.0 - from) * Vector2(Pieces.LEVEL, Pieces.STAIR_RUN).length()), turn * Basis(Vector3.RIGHT, slope))
		"roof", "skylight":
			var mask := 0
			for d in 4:
				var side := p.cell + Pieces.DIRS[d]
				if Pieces.role(kind_in(key(side, 1))) == "roof":
					mask |= 1 << d
				if Pieces.role(kind_in(key(side + Pieces.DIRS[(d + 1) % 4], 1))) == "roof":
					mask |= 16 << d
			p.parts["paper_shape"] = mask
			var mesh := Pieces.roof(mask)
			if p.kind == "skylight":
				Homely.furnish(self, p, root, body, mask)
			else:
				DeckSkin.put(self, root, DeckSkin.roof(mask)).set_instance_shader_parameter("snow_cap", true)    # seasons
			var shape := ConcavePolygonShape3D.new()
			shape.backface_collision = true
			shape.set_faces(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
			var col := CollisionShape3D.new()
			col.shape = shape
			body.add_child(col)
		"pod", ReefHome.DOME, ReefHome.TUNNEL:
			ReefRooms.furnish(self, p, root, body)
		ReefHome.WINDOW, ReefHome.DOOR, ReefHome.CHUTE:
			ReefFittings.furnish_edge(self, p, root, body)
		"dug":
			var mask := 0
			for d in 4:
				var turn := Pieces.dir_basis(d)
				if side_open(p.cell, d):
					mask |= 1 << d
					if not is_room(p.cell + Pieces.DIRS[d]):
						# A way out: a timber frame and a doorstep across the cleared rock.
						_mesh(root, Pieces.plain("mine_door")).basis = turn
						_block(body, turn * Vector3(0, -0.08, -1.5 - DOORSTEP * 0.5), Vector3(3, 0.16, DOORSTEP), turn)
				else:
					_block(body, turn * Vector3(0, 1.25, -1.46), Vector3(3, 2.5, 0.12), turn)
			for d in 4:
				var one := Pieces.DIRS[d]
				var two := Pieces.DIRS[(d + 1) % 4]
				if is_room(p.cell + one) and is_room(p.cell + two) and is_room(p.cell + one + two):
					mask |= 64 << d
				else:
					_block(body, (Vector3(one) + Vector3(two)) * 1.42 + Vector3(0, 1.25, 0), Vector3(0.2, 2.5, 0.2))
			if is_room(p.cell + up) or slots.has(key(p.cell + up, 0)):
				mask |= 16
			else:
				_block(body, Vector3(0, 2.46, 0), Vector3(3, 0.1, 3))
			if has_hatch(p.cell):
				mask |= 32
			else:
				_block(body, Vector3(0, -0.08, 0), Vector3(3, 0.16, 3))
			p.parts["room_shell"] = mask
			_mesh(root, Pieces.dug(mask, posmod(p.cell.x * 7 + p.cell.y * 3 + p.cell.z * 5, 5)))
		_:
			if p.kind in RoomFurniture.PIECES:
				RoomFurniture.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind in Cookbook.PIECES:
				KitchenLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind in Homely.NEW:
				Homely.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind == Picnic.KIND:
				Picnic.furnish(self, p, root)
				add_child(root)
				_dress(p)
				return
			if p.kind == DeliveryData.CRATE:
				DeliveryLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind == CableData.HOUSE:
				CableLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind == PrintData.COUNTER:
				PrintCounter.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind == ElectricData.BAR:
				BarLooks.furnish(self, p, root, body)
				_furnish(p, root)
				add_child(root)
				_dress(p)
				return
			if p.kind in FieldData.KINDS:
				world.fields.furnish(p, root, body)
				_furnish(p, root)
				add_child(root)
				_dress(p)
				return
			if p.kind == ClawData.KIND:
				world.claw.view.furnish(p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind == FarmStand.KIND:
				FarmStandLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if TidyData.PIECES.has(p.kind):
				TidyLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind in SeaAnimals.KINDS:
				farm.furnish(p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind in CafeData.KINDS:
				CafeLooks.furnish(self, p, root, body)
				_furnish(p, root)
				add_child(root)
				_dress(p)
				return
			if CafeLoft.PIECES.has(p.kind):
				CafeLoftLooks.furnish(self, p, root, body)
				_furnish(p, root)
				add_child(root)
				_dress(p)
				return
			if p.kind in [ScoopData.BAR, CafeShow.KIND]:
				ScoopLooks.furnish(self, p, root, body)
				ShowLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind in Goods.PIECES:
				GoodsLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind in [PrintData.PRINTER, PrintLooks.KIND]:
				if p.kind == PrintLooks.KIND:
					PrintLooks.furnish(self, p, root, body)
				else:
					PrinterLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind in Outings.KINDS:
				Outings.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if ReefHome.PIECES.has(p.kind):
				ReefFittings.furnish_free(self, p, root, body)
				add_child(root)
				_dress(p)
				reef.bell_moved(p)
				return
			if DeepData.PIECES.has(p.kind):
				DeepLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if GreatThings.ours(p.kind) or GreatHoard.ours(p.kind):
				if GreatThings.ours(p.kind):
					GreatThings.furnish(self, p, root, body)
				else:
					GreatHoard.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if NightCards.ours(p.kind):
				NightCards.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind == StarScope.KIND:
				StarScope.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if SeaPower.PIECES.has(p.kind):
				SeaLooks.furnish(self, p, root, body)
				add_child(root)
				_dress(p)
				return
			if p.kind == "sprinkler":
				_mesh(root, Pieces.plain("sprinkler_post"))
			elif p.kind == "sign":
				_mesh(root, Pieces.plain("sign_post"))
			elif p.kind == "lamp":
				_mesh(root, Pieces.plain("lamp_post"))
			elif p.kind == "bunting":
				_wind_mesh(p, _mesh(root, Pieces.plain(p.kind), Scenery.moving(Scenery.Motion.CLOTH)))
			elif p.kind == "flower_bed":
				_wind_mesh(p, _mesh(root, Pieces.plain(p.kind), Scenery.moving(Scenery.Motion.STEM, 0.22)))
			elif p.kind in WallSnap.HANGS:
				p.parts["hung"] = WallSnap.on_wall(self, p)
				_mesh(root, Pieces.plain(p.kind + ("_hung" if p.parts.hung else "")))
			elif p.kind == "turbine" and p.data.get("sails", false):
				_mesh(root, Pieces.plain("sail_wheel"))
			elif not p.kind in ["aquarium", "castle"]:
				_mesh(root, Pieces.plain(p.kind))
			p.parts["body"] = body
			var size := size_of(p.kind, p.data)
			match p.kind:
				NeighbourPeople.MAT:
					NeighbourLooks.pick_mat(root, p.id, size)
				"castle":
					pass
				"trophy_shelf":
					RacePieces.fit_shelf(self, body)
				"trophy", "tool_wall":
					_block(body, Vector3(0, 1.55, 0), Vector3(size.x, 1.0, 0.14))
				"sunfurnace":
					_block(body, Vector3(0, 0.4, 0), Vector3(1.0, 0.8, 1.0))
				"lamp", "stool", "turbine", "work_light":
					_block(body, Vector3(0, size.y * 0.5, 0), Vector3(0.34, size.y, 0.34))
				"sunflower_panel", "sail_wheel":
					_block(body, Vector3(0, size.y * 0.43, 0), Vector3(0.53, size.y * 0.86, 0.53))
				"string_lights":
					for x: float in [-1.42, 1.42]:
						_block(body, Vector3(x, 1.14, 0), Vector3(0.24, 2.28, 0.24))
				"bunting":
					for x: float in [-1.4, 1.4]:
						_block(body, Vector3(x, 1.1, 0), Vector3(0.12, 2.2, 0.12))
				"rug":
					_block(body, Vector3(0, 0.015, 0), Vector3(2.4, 0.03, 1.6))
				"flower_bed":
					_block(body, Vector3(0, 0.1, 0), Vector3(2.7, 0.2, 1.4))
				Greenhouse.KIND:
					GreenhouseLooks.furnish(self, p, root, body)
				SeaCrops.BED:
					ReefPlanter.furnish(self, body)
				GrowShelf.KIND:
					GrowShelf.furnish(self, p, root, body)
				"chair", "rocking_chair", "bench":
					_block(body, Vector3(0, info.seat * 0.5, 0), Vector3(size.x, info.seat, 0.55))
					_block(body, Vector3(0, 0.8, 0.3), Vector3(size.x, 0.7, 0.1))
				_:
					if p.kind.begins_with(NeighbourPeople.PORTRAIT):
						_block(body, Vector3(0, 1.28, 0), Vector3(0.79, 0.76, 0.19))
					else:
						_block(body, Vector3(0, size.y * 0.5, 0), size * 0.94 + Vector3(0, size.y * 0.06, 0))
			_furnish(p, root)
			PowerLooks.furnish(self, p, root)
			if Waterworks.CAPACITY.has(p.kind):
				WaterLooks.furnish(self, p, root)
	add_child(root)
	_dress(p)


## A deck or hatch that stands on posts of its own: nothing below carries it.
func _on_legs(c: Vector3i) -> bool:
	var p := piece_in(key(c, 0))          # not the old pier: that has its own
	if p == null or not Pieces.role(p.kind) in ["floor", "hatch"] or is_room(c):
		return false
	var at := Pieces.center(c)
	return not _carried(c) and at.y - world.ground_at(at + Vector3(0, 0.6, 0)) <= MAX_LEG


func _carried(c: Vector3i) -> bool:
	var below := c - Vector3i(0, 1, 0)
	if slots.has(key(below, 0)) or slots.has(key(below, 1)):
		return true
	for d in 4:
		if slots.has(edge_key(below, d)):
			return true
	return false


## What stands free on the ground or a floor, by cell, so that a big base needn't be walked for every leg.
func _standing(x: int, z: int) -> Array:
	if _free_stale:
		_free_stale = false
		_free_by_cell.clear()
		for p: Piece in pieces.values():
			var info: Dictionary = Pieces.LIST[p.kind]
			if info.slot != "free" or info.get("flat", false) or info.get("small", false) or RoomFurniture.mounted(p.kind) or Trees.SECONDS.has(p.kind):
				continue
			var c := Pieces.cell_of(p.pos)
			_free_by_cell.get_or_add(Vector2i(c.x, c.z), []).append(p)
	return _free_by_cell.get(Vector2i(x, z), [])


## Is this spot in what stands there, between these heights?
static func _covers_spot(p: Piece, spot: Vector2, low: float, high: float, room := LEG) -> bool:
	if p.pos.y > high or top_of(p) < low:
		return false
	var d := (Vector3(spot.x, 0, spot.y) - Vector3(p.pos.x, 0, p.pos.z)).rotated(Vector3.UP, -p.yaw)
	var size := size_of(p.kind, p.data)
	return absf(d.x) < size.x * 0.5 + room and absf(d.z) < size.z * 0.5 + room


func _taken_at(spot: Vector2, low: float, high: float) -> bool:
	var c := Pieces.cell_of(Vector3(spot.x, high, spot.y))
	for x in range(-1, 2):
		for z in range(-1, 2):
			for p: Piece in _standing(c.x + x, c.z + z):
				if _covers_spot(p, spot, low, high):
					return true
	return false


## A leg that would stand in a bed or a stove moves along under the floor to the next free spot.
## Vector2.INF when there's none: the other three hold it.
func _leg_spot(at: Vector3, spot: Vector2) -> Vector2:
	var ground := world.ground_at(Vector3(at.x + spot.x, at.y + 0.3, at.z + spot.y))
	if not _taken_at(Vector2(at.x, at.z) + spot, ground, at.y - 0.2):
		return spot
	for step in range(1, 11):
		for way: Vector2 in [Vector2(-signf(spot.x), 0), Vector2(0, -signf(spot.y)), Vector2(-signf(spot.x), -signf(spot.y))]:
			var there := spot + way * step * 0.25
			ground = world.ground_at(Vector3(at.x + there.x, at.y + 0.3, at.z + there.y))
			if not _taken_at(Vector2(at.x, at.z) + there, ground, at.y - 0.2):
				return there
	return Vector2.INF


## Something was put under a floor or taken away from there: do its legs still stand right?
func _legs_over(p: Piece) -> void:
	var here := Pieces.cell_of(p.pos)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for l in range(0, 4):
				var deck_ := piece_in(key(here + Vector3i(x, l, z), 0))
				if deck_ == null or not deck_.parts.has("legs") or Pieces.center(deck_.cell).y < p.pos.y + 0.2:
					continue
				var at := Pieces.center(deck_.cell)
				if deck_.parts.has("legs_aside") or deck_.parts.legs.any(func(s: Vector2) -> bool: return _covers_spot(p, Vector2(at.x, at.z) + s, -INF, INF)):
					_model(deck_)


## Plants need air: how low a floor may be over a bed.
static func _too_low(bed: Piece, floor_y: float) -> bool:
	return floor_y > bed.pos.y + 0.2 and floor_y - 0.16 < bed.pos.y + Garden.SOIL + PLANTS


## Legs down to the ground, unless something below already carries this piece.
func _legs(p: Piece, root: Node3D, longest: float, spread := 1.36) -> void:
	var at := Pieces.center(p.cell)
	p.parts.erase("legs_aside")
	p.parts.erase("legs")
	if _carried(p.cell) or at.y - world.ground_at(at + Vector3(0, 0.6, 0)) > longest:
		return
	var stand: Array[Vector2] = []
	p.parts["legs"] = stand
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			var spot := Vector2(x, z) * spread
			var stout := 1.0
			if spread > 1.0:
				# Decks that meet at this corner share one post, or there's a whole forest below.
				var beside := _on_legs(p.cell + Vector3i(x, 0, 0))
				var behind := _on_legs(p.cell + Vector3i(0, 0, z))
				var across := (beside or behind) and _on_legs(p.cell + Vector3i(x, 0, z))
				# It belongs to the one with the lowest x, then the lowest z.
				if x < 0 and (beside or across) or z < 0 and behind:
					continue
				if beside or across:
					spot.x = x * 1.5
				if behind or across:
					spot.y = z * 1.5
				stout = 1.22 if beside or behind else 1.0
			stand.append(spot)
			var free := _leg_spot(at, spot)
			if free != spot:
				p.parts["legs_aside"] = true
				if free == Vector2.INF:
					continue
				spot = free
			var ground := world.ground_at(Vector3(at.x + spot.x, at.y + 0.3, at.z + spot.y))
			var tall := at.y - ground + 0.3
			if tall > 0.35:
				var leg := DeckSkin.put(self, root, DeckSkin.leg())
				leg.position = Vector3(spot.x, -0.1, spot.y)
				leg.scale = Vector3(stout, minf(tall, longest + 5.0), stout)
				leg.set_instance_shader_parameter("deck_rim", Vector4(-1, 0, 2.0 if ground < -0.1 else 0.0, 0))


## Where a floor is set into a slope: low stone walls that hold the earth back.
func _banks(p: Piece, root: Node3D, body: StaticBody3D) -> void:
	var at := Pieces.center(p.cell)
	if world.caves.is_inside(at + Vector3(0, 1, 0)):
		return
	var kit := MeshKit.new()
	for d in 4:
		if slots.has(key(p.cell + Pieces.DIRS[d], 0)) or is_room(p.cell + Pieces.DIRS[d]):
			continue
		var turn := Pieces.dir_basis(d)
		var last := -1.0
		for i in 7:
			var x := -1.5 + i * 0.5
			var out := turn * Vector3(x, 0, -1.5)
			var tall := minf(world.terrain.height(at.x + out.x, at.z + out.z) - at.y, MAX_CUT + 0.4)
			if i > 0 and maxf(tall, last) > 0.0:
				var a := maxf(last, -0.1) + 0.1
				var b := maxf(tall, -0.1) + 0.1
				var top := maxf(a, b)
				kit.box(turn * Vector3(x - 0.25, top * 0.5 - 0.12, -1.585), Vector3(0.5, top + 0.1, 0.16), [Color("a39a8e"), Color("958b80"), Color("b0a698")][(i + d) % 3], turn)
				_block(body, turn * Vector3(x - 0.25, top * 0.5 - 0.12, -1.585), Vector3(0.5, top + 0.1, 0.16), turn)
			last = tall
	if not kit.verts.is_empty():
		_mesh(root, kit.commit())


func _smoke_emit(p: Piece, lit: bool) -> void:
	if Net.dedicated:
		return
	var cell := Vector2i(floori(p.pos.x / SMOKE_TILE), floori(p.pos.z / SMOKE_TILE))
	var list: Dictionary = _smoke_sources.get(cell, {})
	if lit and p.kind == "fireplace" and world.wind_sheltered(p.pos + Vector3.UP * 0.65):
		lit = false                    # indoors it draws up the chimney: a puff hung under the ceiling
	if lit:
		var at := p.pos + Vector3.UP * (0.47 if p.kind == "campfire" else 1.94)
		if p.kind == "fireplace":
			at = p.pos + Vector3(0, 2.43, -0.21).rotated(Vector3.UP, p.yaw)
		var sheltered := world.wind_sheltered(p.pos + Vector3.UP * 0.65)
		var source := Vector4(at.x, at.y, at.z, float(sheltered))
		if list.has(p.id) and list[p.id] == source:
			return
		list[p.id] = source
		_smoke_sources[cell] = list
	elif not list.erase(p.id):
		return
	if _smoke_dirty.is_empty():
		_rebuild_smoke.call_deferred()
	_smoke_dirty[cell] = true


func _rebuild_smoke() -> void:
	for cell: Vector2i in _smoke_dirty:
		var sources: Dictionary = _smoke_sources[cell]
		var tile: MultiMeshInstance3D = _smoke_tiles.get(cell)
		if sources.is_empty():
			if tile != null:
				tile.queue_free()
			_smoke_tiles.erase(cell)
			_smoke_sources.erase(cell)
			continue
		if tile == null:
			tile = MultiMeshInstance3D.new()
			tile.position = Vector3(cell.x + 0.5, 0.0, cell.y + 0.5) * SMOKE_TILE
			tile.extra_cull_margin = 4.0
			tile.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			tile.material_override = Scenery.drift_material(2)
			Settings.draw_until(tile, 55.0)
			add_child(tile)
			_smoke_tiles[cell] = tile
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = Scenery.smoke_mesh()
		mm.instance_count = sources.size()
		var i := 0
		for id: int in sources:
			var at: Vector4 = sources[id]
			mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(at.x, at.y, at.z) - tile.position))
			mm.set_instance_custom_data(i, Color(fposmod(id * 0.618, 1.0), 0.0, 0.0, at.w))
			i += 1
		tile.multimesh = mm
	_smoke_dirty.clear()


func _sign_font() -> TextMesh:
	var text := TextMesh.new()
	text.font = preload("res://assets/fonts/Jersey15.ttf")
	text.font_size = 48
	text.pixel_size = 0.0042
	text.width = 330
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.depth = 0.004
	return text


func _sign_text(text: TextMesh, words: MeshInstance3D, label: String) -> void:
	if text.text == label:
		return
	text.text = label
	words.mesh = null
	if label.strip_edges().is_empty():
		return
	var arrays := text.surface_get_arrays(0)
	if arrays.is_empty():
		return
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bound := text.get_aabb()
	var fit := minf(1.0, minf(1.42 / maxf(bound.size.x, 0.01), 0.47 / maxf(bound.size.y, 0.01)))
	var center := bound.get_center()
	for i in verts.size():
		verts[i] = (verts[i] - center) * fit + Vector3(0, 1.06, 0.083)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var letters := ArrayMesh.new()
	letters.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	words.mesh = letters


func _glow(root: Node3D, at: Vector3, color: Color, reach: float, energy: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.light_color = color
	light.omni_range = reach
	light.light_energy = energy
	light.position = at
	light.distance_fade_enabled = true
	light.distance_fade_begin = 60.0
	light.distance_fade_length = 20.0
	root.add_child(light)
	return light


## Extra parts that change while the piece is in use.
func _furnish(p: Piece, root: Node3D) -> void:
	var bulb: Dictionary = Pieces.LIST[p.kind].get("light", {})
	if not bulb.is_empty():
		_glow(root, Vector3(0, bulb.height, 0), Color.from_string(bulb.color, Color("ffcf87")), bulb.reach, bulb.energy)
	if p.kind == "sea_glass_chime":
		_wind_mesh(p, _mesh(root, FindLooks.chime_pendants(), Scenery.moving(Scenery.Motion.HANG, 1.04)))
		Homely._watch(self, p, root, 1.75)
	if is_machine(p.kind):
		_making.furnish(self, p, root)
	if p.kind in RacePieces.RIBBONS:
		RacePieces.ribbon_label(root, p.data.get("inscription", ""))
	match p.kind:
		"trophy":
			var words := Label3D.new()
			words.position = Vector3(0, 1.36, 0.07)
			words.pixel_size = 0.0026
			words.font_size = 40
			words.outline_size = 0
			words.modulate = Color("5b3a12")
			words.double_sided = false
			root.add_child(words)
			p.parts["words"] = words
		"turbine" when p.data.get("sails", false):
			PowerLooks.sails(self, p, root)
		"turbine":
			var rotor := _mesh(root, Pieces.plain("turbine_blades"), Scenery.moving(Scenery.Motion.ROTOR))
			rotor.position = Vector3(0, 4.25, -0.4)
			_wind_mesh(p, rotor)
		"moon_lamp":
			p.parts["light"] = _glow(root, Vector3(0, 0.5, 0), Color("fff0c8"), 7.5, 1.3)
		"candle":
			p.parts["light"] = _glow(root, Vector3(0, 0.6, 0), Color("ffc46b"), 5.0, 1.0)
		"work_light":
			p.parts["light"] = _glow(root, Vector3(0, 2.0, 0.5), Color("fff6dc"), 13.0, 2.4)
		"sign":
			_wind_mesh(p, _mesh(root, Pieces.plain("sign_board"), Scenery.moving(Scenery.Motion.HANG, 1.48)))
			var words := _mesh(root, null, Scenery.moving(Scenery.Motion.LETTERS, 1.48))
			_wind_mesh(p, words)
			p.parts["words"] = _sign_font()
			p.parts["letters"] = words
		"lamp":
			var swinging := Scenery.moving(Scenery.Motion.HANG, 1.64)
			_wind_mesh(p, _mesh(root, Pieces.plain("lamp_top"), swinging))
			var glow := _mesh(root, Pieces.plain("lamp_glow"), swinging)
			_wind_mesh(p, glow)
			p.parts["glow"] = glow
			p.parts["light"] = _glow(root, Vector3(0, 1.34, 0), Color("ffcf87"), 11.0, 1.8)
		"crystal_lamp":
			p.parts["light"] = _glow(root, Vector3(0, 1.2, 0), Color("a8e0ff"), 17.0, 2.6)
		"planter", "compost_bin", "scarecrow", "greenhouse", SeaCrops.BED, GrowShelf.KIND, FieldData.ROW:
			GardenLooks.setup(self, p, root)
		"sprinkler", "garden_pump":
			if p.kind == "sprinkler":
				p.parts["head"] = _mesh(root, Pieces.plain("sprinkler_head"))
			var drops := CPUParticles3D.new()
			drops.position.y = 0.64
			drops.emitting = false
			drops.amount = 16
			drops.lifetime = 1.0
			drops.one_shot = true
			drops.explosiveness = 0.75
			drops.spread = 11.0
			drops.gravity = Vector3(0, -4.0, 0)
			drops.initial_velocity_min = 2.0
			drops.initial_velocity_max = 4.8
			drops.mesh = Pieces.plain("sprinkler_drop")
			drops.material_override = _wood
			drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(drops)
			p.parts["drops"] = drops
		"tank":
			var glass := _mesh(root, Pieces.plain("tank_water"), _glass)
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		"trap":
			p.parts["fish"] = Node3D.new()
			root.add_child(p.parts["fish"])


## Brings the changing parts in line with the data.
func _dress(p: Piece) -> void:
	if p.kind in LittleCare.KINDS:
		world.little.dress_nests()
		return
	if DiveGear.PIECES.has(p.kind):
		if p.parts.has("air_light"):
			p.parts.air_light.light_energy = 0.32 + DiveWorld.air_left(p) / DiveGear.BELL_AIR
		return
	if p.kind == GrandData.CHANDELIER:
		GrandLooks.dress(self, p)
	if AnimalHome.managed(p.kind):
		animals.dress(p)
		return
	if Trees.SECONDS.has(p.kind):
		Trees.dress(self, p)
		return
	var d := p.data
	if p.kind == "turbine" and p.parts.has("was") and p.parts.was.get("sails", false) != d.get("sails", false):
		_model(p)                      # blades off, sails on
		return
	if p.kind == PrintData.PRINTER and int(p.parts.get("level", 0)) != PrintWork.level(p):
		_model(p)                      # a better one stands there
		return
	var was: Dictionary = p.parts.get("was", {})
	p.parts["was"] = d.duplicate()
	_paint(p)
	room_surfaces.dress(self, p)
	if DeckData.PIECES.has(p.kind):
		deck.dress(p, was)
		return
	if p.kind == Bundles.KIND:
		Bundles.dress(self, p)
	if GiftThings.has(p.kind):
		GiftThings.dress(self, p, was)
		return
	if p.kind in RoomFurniture.PIECES:
		RoomFurniture.dress(p, was)
		return
	if p.kind in Cookbook.PIECES or p.kind in Cookbook.SURFACES:
		KitchenLooks.dress(self, p)
		if p.kind in Cookbook.PIECES:
			return
	if p.kind in Homely.NEW:
		Homely.dress(self, p)
		return
	if p.kind == DeliveryData.CRATE:
		DeliveryLooks.dress(self, p)
		return
	if p.kind == CableData.HOUSE:
		CableLooks.dress(p)
		return
	if p.kind == PrintData.COUNTER:
		PrintCounter.dress(p)
		return
	if p.kind in LivelyData.KINDS:
		world.cafe.lively.dress(p, was)
		return
	if p.kind == FieldData.TABLE:
		BoxView.dress(p)
		return
	if p.kind == ClawData.KIND:
		world.claw.view.dress(p)
		return
	if p.kind == PrintLooks.KIND:
		world.benches.toys.changed(p)           # a top that spins, a bell: src/brass
		return
	if p.kind == FarmStand.KIND:
		FarmStandLooks.dress(self, p)
		return
	if SeaPower.PIECES.has(p.kind):
		SeaLooks.dress(self, p)
		power.dress(p)
		return
	if p.kind in SeaAnimals.KINDS:
		farm.dress(p, was)
		return
	var old_turbine := p.kind == "turbine" and not Power.available()
	if old_turbine or p.kind == "sprinkler":
		_animated[p.id] = p
	else:
		_animated.erase(p.id)
	match p.kind:
		"aquarium":
			if d.get("w") == null:
				d.merge(Cute.fresh_tank())
			var shape := [d.shape, d.w, d.h, d.d, d.sand, d.plants, d.decor]
			if p.parts.get("shape") != shape:
				p.parts["shape"] = shape.duplicate(true)
				for old: String in ["solid", "glass", "water"]:
					if p.parts.has(old):
						p.parts[old].queue_free()
				p.parts["solid"] = _mesh(p.node, Cute.tank_solid(d))
				p.parts["glass"] = _mesh(p.node, Cute.tank_glass(d), _tank_glass)
				p.parts["glass"].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				p.parts["water"] = _glow(p.node, Vector3(0, Cute.STAND + d.h * 0.8, 0), Color("bfeaff"), maxf(d.w, 1.2) + 1.2, 0.7)
				for c in p.parts.body.get_children():
					c.queue_free()
				_block(p.parts.body, Vector3(0, (Cute.STAND + d.h) * 0.5, 0), Vector3(d.w, Cute.STAND + d.h, d.d))
				_paint(p)
			PetFish.dress_aquarium(self, p, _swim)
		"castle":
			if p.parts.has("sand"):
				p.parts.sand.queue_free()
			var ground := sand_ground(p.pos, p.yaw)
			var sand := _mesh(p.node, Cute.castle(d.bits, ground), Scenery.moving(Scenery.Motion.CLOTH))
			_wind_mesh(p, sand)
			p.parts["sand"] = sand
			for c in p.parts.body.get_children():
				c.queue_free()
			for c: Vector3i in d.bits:
				var col: CollisionShape3D
				if Cute.is_solid(d.bits, c):
					col = _block(p.parts.body, (Vector3(c) + Vector3(0, 0.5, 0)) * Cute.BIT, Vector3.ONE * Cute.BIT)
				else:
					var f := Cute.loose_frame(int(d.bits[c]), d.bits, c, ground.call(c) if c.y == 0 and ground.is_valid() else 0.0)
					var tall := 1.6 if int(d.bits[c]) % 32 == 11 else 0.14
					col = _block(p.parts.body, Vector3(c) * Cute.BIT + f * Vector3(0, tall * 0.5 * Cute.BIT, 0), Vector3(0.2 if tall > 1.0 else 0.8, tall, 0.2 if tall > 1.0 else 0.8) * Cute.BIT, f.basis)
				col.set_meta("cell", c)
		"trophy":
			if p.parts.has("fish"):
				p.parts.fish.queue_free()
				p.parts.erase("fish")
			p.parts.words.text = "Catch something great"
			if d.get("species", -1) >= 0:
				var f := _mesh(p.node, FishMesh.get_mesh(int(d.species)), _swim)
				# On the board and off the words, however tall it is.
				var tall := f.mesh.get_aabb()
				f.scale = Vector3.ONE * minf(0.85 if int(d.species) not in [3, 5] else 1.02, 0.64 / tall.size.y)
				f.position = Vector3(0, 1.74 - tall.get_center().y * f.scale.y, 0.16)
				f.rotation.y = PI / 2
				p.parts["fish"] = f
				p.parts.words.text = "%s, %s   %s" % [FishDB.LIST[int(d.species)].name, Hud.kilos(d.weight), d.get("who", "")]
		"moon_lamp", "candle", "work_light":
			p.parts.light.visible = d.get("on", true) and not d.get("neighbour_dark", false)
		"crystal_lamp":
			p.parts.light.visible = not d.get("neighbour_dark", false)
		"pot", "vase":
			if p.parts.has("plants"):
				p.parts.plants.queue_free()
				p.parts.erase("plants")
			if d.get("flower", "") in Items.FLOWERS:
				var kit := MeshKit.new()
				for i in (3 if p.kind == "pot" else 4):
					var a := i * 2.2
					var out := Vector3(cos(a), 0, sin(a)) * (0.07 if p.kind == "pot" else 0.025)
					Plants.flower(kit, d.flower, out + Vector3(0, 0.26 if p.kind == "pot" else 0.3, 0), 1.0 + 0.1 * (i % 2), a)
				var plant := _mesh(p.node, kit.commit(), Scenery.moving(Scenery.Motion.STEM, 0.26 if p.kind == "pot" else 0.3))
				p.parts["plants"] = plant
				_wind_mesh(p, plant)
		"figurine":
			if p.parts.has("fish"):
				p.parts.fish.queue_free()
			var fish := _mesh(p.node, FishMesh.get_mesh(clampi(int(d.get("species", 0)), 0, FishDB.LIST.size() - 1)), _swim)
			fish.scale = Vector3.ONE * 0.42
			fish.position = Vector3(0, 0.33, 0)
			fish.rotation.y = PI / 2
			p.parts["fish"] = fish
		"sign":
			_sign_text(p.parts.words, p.parts.letters, str(d.get("text", "")).left(60))
		ReefHome.FEEDER:
			ReefFittings.dress(self, p)
		ReefHome.LIFT:
			reef.bell_moved(p)
		"door":
			var leaf: Node3D = p.parts.leaf
			var open: bool = d.get("open", false)
			if was.get("open", open) != open:
				Sfx.play_at("door", p.node.global_position, 0.0, 1.0 if open else 0.85)
			leaf.create_tween().tween_property(leaf, "rotation:y", DOOR_WIDE * float(d.get("swing_side", 1.0)) if open else 0.0, 0.25)
		"lamp":
			p.parts.glow.visible = d.get("on", true) and not d.get("neighbour_dark", false)
			p.parts.light.visible = p.parts.glow.visible
		"planter", "compost_bin", "greenhouse", SeaCrops.BED, GrowShelf.KIND, FieldData.ROW:
			GardenLooks.dress(self, p)
			SeaGuests.dress(self, p)
			if p.kind == Greenhouse.KIND:
				GreenhouseLooks.dress(p, was)
		"trap":
			var pen: Node3D = p.parts.fish
			for c in pen.get_children():
				c.queue_free()
			for i in d.get("fish", []).size():
				var f := _mesh(pen, FishMesh.get_mesh(d.fish[i].species), _swim)
				f.scale = Vector3.ONE * 0.4
				f.position = Vector3(-0.2 + 0.4 * (i % 2), 0.3 + 0.18 * (i / 2), -0.15 + 0.3 * (i % 2))
				f.rotation.y = i * 1.4
		"tank":
			PetFish.dress_tank(self, p, _swim)
		PictureBox.KIND:
			PictureBox.dress(self, p)
		Bedding.TWO, CoupleThings.HEARTS:
			CoupleThings.dress(p, world)
	if is_store(p.kind) or is_machine(p.kind) or TidyData.PIECES.has(p.kind):
		TidyLooks.dress(self, p)
	if is_machine(p.kind):
		_making.dress(self, p)
	if Power.KINDS.has(p.kind):
		power.dress(p)
	if Waterworks.CAPACITY.has(p.kind):
		WaterLooks.dress(p)
		water.level_changed(p, int(was.get("water", 0)))


## Painted windows become coloured glass.
func _stained_glass(color: Color) -> StandardMaterial3D:
	if color.a == 0.0:
		return _glass
	if not _stained.has(color):
		var m: StandardMaterial3D = _glass.duplicate()
		m.albedo_color = Color(color.r, color.g, color.b, 0.5)
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = 0.18
		_stained[color] = m
	return _stained[color]


## Flower paint over the whole piece.
func _paint(p: Piece) -> void:
	var color := Color(1, 1, 1, 0)
	if p.data.has("paint"):
		color = Items.LIST[Items.FLOWERS[clampi(int(p.data.paint), 0, Items.FLOWERS.size() - 1)]].flower
		color.a = 0.88
	var split := p.data.has("paint_trim") and RoomFinishes.has_trim(p.kind)
	var trim := RoomPaint.trim_color(p) if split else Color.TRANSPARENT
	if p.kind in RoomFurniture.PIECES:
		RoomFurniture.paint(p, color, trim if split else color)
	for mi: MeshInstance3D in p.node.find_children("*", "MeshInstance3D", true, false):
		if (mi.material_override == _wood or mi.material_override == DeckSkin.material() or mi.has_meta("reef_shell")) and not mi.get_meta("keep_color", false):
			mi.set_instance_shader_parameter("paint", color)
			if split:
				RoomPaint.apply(mi, p.kind, trim)
		elif p.kind == "window":
			mi.material_override = _stained_glass(color)
	if ReefHome.is_room(p.kind):
		reef.tint(p)


func _process(delta: float) -> void:
	if not Net.dedicated:
		Homely.sky()
		Tower.turn(self)
		_homely_tick -= delta
		if _homely_tick <= 0.0:
			_homely_tick = 0.25
			Homely.ambience(self, _homely_effects)
			GrandLooks.strike(self)
	_making.update(self, delta)
	_pet_fish_views.render(get_viewport().get_camera_3d(), delta)
	for p: Piece in _animated.values():
		if p.kind == "sprinkler":
			p.parts.head.rotation.y += delta * 1.4
