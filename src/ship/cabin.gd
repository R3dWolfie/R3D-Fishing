class_name Cabin
extends RefCounted
## Rooms on the Willow's deck, and everything that stands in the Coconut. What the room of a
## ship is like is in ShipRoom, the rest is the same for both. On the Willow walls, windows and doors stand on a little grid of the
## boat's own, roofs go on top, furniture stands anywhere on the boards. All of it is
## kept in the boat's space, drawn as one mesh that leans with the hull, and saved with
## the boat. Slots are Vector3i(x, row, kind): 1 a roof over a cell, 2 a wall along the
## boat, 3 a wall across it.

const CELL := 1.8
const COLS := 2
const ROWS := 3
const FRONT := -2.55               # the front edge of the grid
const MOST := 48
const REACH := 5.5
const TALL := 2.15                 # walls on a boat are a little lower than at home
const EDGE_LOOK := Vector3(0.6, 0.86, 1.0)
const ROOF_LOOK := Vector3(0.6, 0.36, 0.6)   # flatter, so the captain sees past them
const EDGES := ["wall", "window", "round_window", "glass_wall", "door", "half_wall", "rail"]
const TOPS := ["roof", "skylight"]
const LOW := ["half_wall", "rail"]
const DOOR_GAP := 0.372            # half the opening of a door at boat size
const FEET := 0.2
const HOLDS := ["chest", "parts_shelf", CafeData.ICEBOX]
## Pieces that need the ground, the garden or the sea under them.
const ASHORE := ["planter", "barrel", "water_tank", "sun_still", "kettle_still", "water_filter", "compost_bin", "scarecrow",
	"sprinkler", "frog_pond", "trap", "greenhouse", "tree_palm", "tree_pine", "castle", "flower_bed", "stepping_stones", "hot_tub", "trophy", "aquarium", "tank", Keepsakes.KIND, Bedding.TWO, Picnic.KIND, CoupleThings.HEARTS] + Orchard.KINDS + [FarmStand.KIND, DeliveryData.CRATE, CableData.HOUSE] + SeaAnimals.KINDS + Garden.LOOSE + GrandData.FREE + ElectricData.KINDS + LivelyData.KINDS + FieldData.KINDS + FairData.KINDS
const FIRE := ["campfire", "kiln", "sunfurnace"]
## Where the light sits, its colour, reach and strength, and whether it starts lit.
const LIGHTS := {
	"lamp": [Vector3(0, 1.34, 0), Color("ffcf87"), 7.5, 1.5, true],
	"crystal_lamp": [Vector3(0, 1.2, 0), Color("a8e0ff"), 9.0, 1.9, true],
	"candle": [Vector3(0, 0.6, 0), Color("ffc46b"), 4.5, 0.9, true],
	"moon_lamp": [Vector3(0, 0.5, 0), Color("fff0c8"), 6.0, 1.1, true],
	"garden_light": [Vector3(0, 0.45, 0), Color("ffd9a0"), 4.0, 0.8, true],
	"stove": [Vector3(0, 0.55, 0.45), Color("ff9a52"), 5.0, 1.3, false],
	"fireplace": [Vector3(0, 0.55, 0.45), Color("ff9a52"), 6.5, 1.6, false],
	WinterTree.KIND: [Vector3(0, 1.0, 0.7), Color("ffcd86"), 4.4, 0.75, true],
}
const MOST_LIGHTS := 6
const HELM_SEE := 0.5              # how see-through the roofs get for whoever steers
const HELM_LIFT := 0.6             # and how much taller the captain sits under a roof


class Room:
	var id := 0
	var kind := ""
	var slot := Vector3i(-1, -1, 0)
	var pos := Vector3.ZERO
	var yaw := 0.0
	var data := {}

	func row() -> Array:
		return [id, kind, slot, pos, yaw, data]


## Many models into one, so a boat full of furniture is one draw.
class Merge:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()

	func add(mesh: Mesh, xform: Transform3D) -> void:
		if mesh == null:
			return
		var turn := Transform3D(xform.basis.inverse().transposed(), Vector3.ZERO)
		var a := CabinMoves.corners(mesh)
		if a.is_empty():
			return
		verts.append_array(xform * (a[0] as PackedVector3Array))
		norms.append_array(turn * (a[1] as PackedVector3Array))
		cols.append_array(a[2])

	func commit(into: ArrayMesh = null) -> ArrayMesh:
		if verts.is_empty():
			return into
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		var mesh := into if into != null else ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return mesh


var ship: Ship
var plan: ShipRoom                 # where its floor is and what fits
var rooms := {}                    # id -> Room
var slots := {}                    # slot -> id
var strangers: Array = []          # saved pieces this copy doesn't know, kept as they were
var _next := 1
var _root: Node3D
var _solid: MeshInstance3D
var _glass: MeshInstance3D
var _moving: MeshInstance3D        # what swings, ticks and flickers: CabinMoves
var _bulbs: MeshInstance3D         # what twinkles
var _steam: MeshInstance3D
var _roof: MeshInstance3D          # roofs and skylights, apart so the helmsman can see through them
var _lights: Array[OmniLight3D] = []
var more_lights := 0               # and those of what runs on sparks, see CocoThings
var _walls: Array = []             # [from, to] in the boat's space, flat
var _things: Array = []            # [middle, yaw, half size]
var beds := 0                      # so asking whose bed is where stays cheap
var sign_id := 0                   # the restaurant's sign on deck, see CafeDeck
var season := -1                   # the one the wreath is dressed for
var changes := 0                   # counts up whenever something was built, moved or opened
var awning := 0                    # cells under the restaurant's own awning, a bit each like roof_cells
var roof_cells := 0                # a bit for each roofed cell, row * COLS + column, for the rain
var _roofs := 0
var _heard := 0

static var _glass_mat: StandardMaterial3D
static var _hull: ConvexPolygonShape3D


func _init(boat: Ship, body: Node3D) -> void:
	ship = boat
	plan = ShipRoom.of(boat.kind)
	_root = Node3D.new()
	_root.name = "Cabin"
	body.add_child(_root)
	_solid = WalnutModel.mesh(_root, null)
	if _glass_mat == null:
		_glass_mat = StandardMaterial3D.new()
		_glass_mat.albedo_color = Color(0.75, 0.95, 1.0, 0.18)
		_glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass_mat.roughness = 0.1
		_glass_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_glass = MeshInstance3D.new()
	_glass.material_override = _glass_mat
	_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(_glass)
	_moving = _part(CabinMoves.skin(), 0.6)
	_bulbs = _part(GiftThings.glow_skin(), 0.0)
	_bulbs.set_instance_shader_parameter("lamp", Vector4(1.0, boat.id % 89, 0.5 if plan.round else 0.0, 0.0))
	_steam = _part(CabinMoves.mist(), 0.6)
	_roof = MeshInstance3D.new()
	_root.add_child(_roof)


func _part(mat: Material, margin: float) -> MeshInstance3D:
	var out := MeshInstance3D.new()
	out.material_override = mat
	out.extra_cull_margin = margin
	if mat != CabinMoves.skin():
		out.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_root.add_child(out)
	return out


# ------------------------------------------------------------------ the little grid

static func edge_ok(slot: Vector3i) -> bool:
	if slot.z == 2:
		return slot.x >= 0 and slot.x <= COLS and slot.y >= 0 and slot.y < ROWS
	if slot.z == 3:
		return slot.x >= 0 and slot.x < COLS and slot.y >= 0 and slot.y <= ROWS
	return false


static func top_ok(slot: Vector3i) -> bool:
	return slot.z == 1 and slot.x >= 0 and slot.x < COLS and slot.y >= 0 and slot.y < ROWS


static func edge_mid(slot: Vector3i) -> Vector3:
	if slot.z == 2:
		return Vector3(-CELL + CELL * slot.x, WillowModel.DECK_Y, FRONT + CELL * (slot.y + 0.5))
	return Vector3(-CELL + CELL * (slot.x + 0.5), WillowModel.DECK_Y, FRONT + CELL * slot.y)


static func edge_yaw(slot: Vector3i) -> float:
	return PI / 2 if slot.z == 2 else 0.0


static func cell_mid(slot: Vector3i) -> Vector3:
	return Vector3(-CELL + CELL * (slot.x + 0.5), WillowModel.DECK_Y, FRONT + CELL * (slot.y + 0.5))


## Every place a wall or a roof could go.
static func all_slots(tops: bool) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	if tops:
		for x in COLS:
			for y in ROWS:
				out.append(Vector3i(x, y, 1))
		return out
	for x in COLS + 1:
		for y in ROWS:
			out.append(Vector3i(x, y, 2))
	for x in COLS:
		for y in ROWS + 1:
			out.append(Vector3i(x, y, 3))
	return out


static func _sides(cell: Vector3i) -> Array[Vector3i]:
	return [Vector3i(cell.x, cell.y, 2), Vector3i(cell.x + 1, cell.y, 2), Vector3i(cell.x, cell.y, 3), Vector3i(cell.x, cell.y + 1, 3)]


static func _next_to(cell: Vector3i) -> Array[Vector3i]:
	return [Vector3i(cell.x + 1, cell.y, 1), Vector3i(cell.x, cell.y + 1, 1), Vector3i(cell.x - 1, cell.y, 1), Vector3i(cell.x, cell.y - 1, 1)]


## The cells a wall stands between.
static func _beside(slot: Vector3i) -> Array[Vector3i]:
	if slot.z == 2:
		return [Vector3i(slot.x - 1, slot.y, 1), Vector3i(slot.x, slot.y, 1)]
	return [Vector3i(slot.x, slot.y - 1, 1), Vector3i(slot.x, slot.y, 1)]


static func free_piece(kind: String) -> bool:
	return Pieces.LIST.has(kind) and Pieces.LIST[kind].slot == "free"


## One that stands on the floor, not on a wall and not in the air.
static func on_floor(kind: String) -> bool:
	return free_piece(kind) and not ShipWalls.hangs(kind) and kind != CosyCorner.LIGHTS


## Why a piece can't come along, in one short sentence.
static func _ashore(kind: String) -> String:
	var info: Dictionary = Pieces.LIST[kind]
	if info.get("wet", false) or SeaAnimals.KINDS.has(kind):
		return "That belongs in the sea"
	if Garden.PIECES.has(kind) or Trees.SECONDS.has(kind) or kind in ["flower_bed", "stepping_stones", "castle", "sprinkler"]:
		return "Earth is too heavy for this boat. A Coconut can carry a planter" if kind == "planter" else "That needs a garden under it"
	if kind in ["aquarium", "tank", "hot_tub", "frog_pond"] or Waterworks.CAPACITY.has(kind):
		return "The water would slosh out of it in the waves"
	if kind == CafeShow.KIND:
		return CafeShow.ABOARD
	if kind == ScoopData.BAR:
		return "Swimmers want sand or a pier to queue on"
	if kind in Outings.KINDS:
		return Outings.ashore(kind)
	if kind in [Keepsakes.KIND, "trophy", CoupleThings.HEARTS] or RacePieces.LIBRARY.has(kind):
		return "Everything would fall off it in the waves"
	if kind == Bedding.TWO:
		return "There's only room for a bed for one"
	if AnimalHome.PIECES.has(kind):
		return "The animals would rather stay ashore"
	if info.get("wall_prop", false) or RoomFurniture.mounted(kind):
		return "That won't hang on the wall of a boat"
	if info.get("tab", "") == "Power" or SeaPower.PIECES.has(kind):
		return "There are no sparks on this boat to share"
	if info.get("tab", "") == "Work":
		return "Too big and heavy for a boat"
	return "There's no place for that on a boat"


## Can this kind of piece go on a boat at all? "" when it can.
static func allowed(kind: String) -> String:
	if not Pieces.LIST.has(kind):
		return "Choose a piece"
	if kind in FIRE:
		return "An open fire would burn the deck. A clay stove is safe"
	if kind == CafeLoft.KIND:
		return "Too big and heavy for a boat"
	if kind in EDGES or kind in TOPS:
		return ""
	if ShipWalls.hangs(kind) or kind == CosyCorner.LIGHTS:
		return ""
	var info: Dictionary = Pieces.LIST[kind]
	if info.slot != "free" or info.get("wall_prop", false) or info.get("wet", false) or RoomFurniture.mounted(kind):
		return _ashore(kind)
	if kind in ASHORE or kind in [ScoopData.BAR, CafeShow.KIND, ElectricData.BAR] or SeaPower.PIECES.has(kind) or AnimalHome.PIECES.has(kind) or DiveGear.PIECES.has(kind) or RacePieces.LIBRARY.has(kind) or Waterworks.CAPACITY.has(kind):
		return _ashore(kind)
	if kind in Outings.KINDS or kind.begins_with(NeighbourPeople.PORTRAIT) or kind == NeighbourPeople.MAT:
		return _ashore(kind)
	if kind in HOLDS or kind in DeckData.ABOARD or info.get("tab", "") in ["", "Home", "Garden"]:
		return ""
	return _ashore(kind)


## The same for this ship. The Coconut's hull is the room.
func fits_here(kind: String) -> String:
	if CocoThings.lives_in(plan, kind):
		return ""
	if kind in CafeData.KINDS:
		return CafeDeck.COCONUT
	if kind == KitchenRules.LONG:
		return CafeDeck.LONG_STOVE
	if not plan.grid and (kind in EDGES or kind in TOPS):
		return "The hull is wall and roof enough"
	if plan.grid and kind == CosyCorner.CHAIR:
		return "It would swing about out here"
	var no := allowed(kind)
	return "An open fire is too smoky in here. A clay stove is fine" if not plan.grid and kind in FIRE else no


# ------------------------------------------------------------------ rules, the same on the host

func why_not(kind: String, slot: Vector3i, pos: Vector3, yaw: float) -> String:
	var no := fits_here(kind)
	if not no.is_empty():
		return no
	var world := ship.yard.world
	if not world.finds.knows_plan(kind):
		return "Find its plan in a buried chest"
	if not world.neighbours.knows(kind):
		return "A neighbour can teach you this piece"
	if not world.isles.knows_plan(kind):
		return world.isles.need_plan(kind)
	var idea := Ideas.for_piece(kind)
	if not Ideas.has(idea):
		return Ideas.price_text(idea)
	var guests := CafeDeck.why_not(ship, kind)
	if not guests.is_empty():
		return guests
	if rooms.size() >= plan.most:
		return "The boat holds no more" if plan.grid else "%s is full of things" % ship.title
	if kind in EDGES:
		return _why_not_edge(slot)
	if kind in TOPS:
		return _why_not_top(slot)
	if ShipWalls.hangs(kind):
		return ShipWalls.why_not(self, kind, pos, yaw)
	return _why_not_free(kind, pos, yaw) if kind != CosyCorner.LIGHTS else ""        # its ends: ShipLights


func _why_not_edge(slot: Vector3i) -> String:
	if not edge_ok(slot):
		return "Walls go on the lines of the deck"
	if slots.has(slot):
		return "Something is already there"
	var mid := edge_mid(slot)
	for room: Room in rooms.values():
		if on_floor(room.kind) and Base._overlap(mid, edge_yaw(slot), Vector3(CELL * 0.5, 0, 0.09), room.pos, room.yaw, Base.size_of(room.kind, room.data) * 0.5):
			return "The %s is in the way" % Pieces.LIST[room.kind].name.to_lower()
	return ""


func _why_not_top(slot: Vector3i) -> String:
	if not top_ok(slot):
		return "Roofs go over the deck"
	if slots.has(slot):
		return "Something is already there"
	if not _stands(slot):
		return "A roof needs a wall under it"
	return ""


## Walls hold a roof up. A roof also reaches over one cell from a roof that has walls.
func _held(cell: Vector3i, without := 0) -> bool:
	for side: Vector3i in _sides(cell):
		var id: int = slots.get(side, 0)
		if id > 0 and id != without and not rooms[id].kind in LOW:
			return true
	return false


func _stands(cell: Vector3i, without := 0) -> bool:
	if _held(cell, without):
		return true
	for other: Vector3i in _next_to(cell):
		var id: int = slots.get(other, 0)
		if id > 0 and id != without and _held(other, without):
			return true
	return false


func _why_not_free(kind: String, pos: Vector3, yaw: float) -> String:
	if not pos.is_finite() or not is_finite(yaw):
		return "Choose a spot"
	var info: Dictionary = Pieces.LIST[kind]
	var half := Base.size_of(kind, {}) * 0.5
	if info.get("small", false):
		var table := table_at(pos)
		if table != null:
			for room: Room in rooms.values():
				if Pieces.LIST[room.kind].get("small", false) and room.pos.distance_to(pos) < 0.28:
					return "The %s is in the way" % Pieces.LIST[room.kind].name.to_lower()
			return ""
	if absf(pos.y - plan.floor_y) > 0.05:
		return "Needs a flat place to stand"
	var room_why := plan.why_not(pos, yaw, half)
	if not room_why.is_empty():
		return room_why
	for slot: Vector3i in slots:
		if slot.z != 1 and Base._overlap(pos, yaw, half, edge_mid(slot), edge_yaw(slot), Vector3(CELL * 0.5, 0, 0.09)):
			return "A wall is in the way"
	for room: Room in rooms.values():
		if not on_floor(room.kind) or Pieces.LIST[room.kind].get("flat", false) != info.get("flat", false):
			continue
		if Pieces.LIST[room.kind].get("small", false) and absf(room.pos.y - plan.floor_y) > 0.05:
			continue
		if Base._overlap(pos, yaw, half, room.pos, room.yaw, Base.size_of(room.kind, room.data) * 0.5):
			return "The %s is in the way" % Pieces.LIST[room.kind].name.to_lower()
	return ""


## The top of a piece something small can stand on.
static func top_of(room: Room) -> float:
	var info: Dictionary = Pieces.LIST[room.kind]
	return room.pos.y + (float(info.top) if info.has("top") else Base.size_of(room.kind, room.data).y * 0.97)


func table_at(at: Vector3) -> Room:
	for room: Room in rooms.values():
		var info: Dictionary = Pieces.LIST.get(room.kind, {})
		if not on_floor(room.kind) or info.get("small", false) or info.get("flat", false) or (room.kind in Homely.NEW and not info.has("top")):
			continue
		if room.kind in LIGHTS or info.has("seat") or room.kind == "bed":
			continue
		if absf(top_of(room) - at.y) > 0.25:
			continue
		var d := (at - room.pos).rotated(Vector3.UP, -room.yaw)
		var size := Base.size_of(room.kind, room.data)
		if absf(d.x) < size.x * 0.5 and absf(d.z) < size.z * 0.5:
			return room
	return null


## Why this can't be taken back, or "".
func why_keep(id: int) -> String:
	var room: Room = rooms.get(id)
	if room == null:
		return "It's already gone"
	if not GiftThings.why_keep(room.kind, room.data).is_empty():
		return GiftThings.why_keep(room.kind, room.data)
	if room.kind in HOLDS and not room.data.get("items", {}).is_empty():
		return "Empty it first"
	if CocoThings.lives_in(plan, room.kind) and not CocoThings.why_keep(ship, room).is_empty():
		return CocoThings.why_keep(ship, room)
	if room.kind in EDGES:
		for cell: Vector3i in _beside(room.slot):
			if slots.has(cell) and not _stands(cell, id):
				return "The roof rests on it"
		var on := ShipWalls.on(self, room)
		if on != null:
			return "Take the %s down first" % Pieces.LIST[on.kind].name.to_lower()
	if room.kind in TOPS:
		for other: Vector3i in _next_to(room.slot):
			if slots.has(other) and not _stands(other, id):
				return "The next roof rests on it"
	if on_floor(room.kind):
		for small: Room in rooms.values():
			if small != room and Pieces.LIST[small.kind].get("small", false) and table_at(small.pos) == room:
				return "Take the things off it first"
	return ""


## Where a piece is, roughly, for reach.
func middle(room: Room) -> Vector3:
	if room.kind in EDGES:
		return edge_mid(room.slot) + Vector3.UP
	if room.kind in TOPS:
		return cell_mid(room.slot) + Vector3.UP * TALL
	return room.pos + FairyLights.reach(room.data) * 0.5 if room.kind == CosyCorner.LIGHTS else room.pos


# ------------------------------------------------------------------ changes

func add(kind: String, slot: Vector3i, pos: Vector3, yaw: float, data := {}) -> Room:
	var room := Room.new()
	room.id = _next
	_next += 1
	room.kind = kind
	room.data = data
	if kind in EDGES or kind in TOPS:
		room.slot = slot
		slots[slot] = room.id
	else:
		room.pos = pos
		room.yaw = wrapf(yaw, -PI, PI)
	rooms[room.id] = room
	refresh()
	return room


func remove(id: int) -> void:
	var room: Room = rooms.get(id)
	if room == null:
		return
	rooms.erase(id)
	if slots.get(room.slot, 0) == id:
		slots.erase(room.slot)
	refresh()


func save() -> Array:
	var out: Array = []
	for room: Room in rooms.values():
		out.append(room.row())
	out.append_array(strangers)
	return out


## From a save or the host. Anything odd is left out; pieces this copy doesn't know are kept.
func load_rows(list: Variant) -> void:
	if list is not Array:
		return
	var seen := hash(list)
	if seen == _heard:
		return
	_heard = seen
	rooms.clear()
	slots.clear()
	strangers.clear()
	_next = 1
	for row: Variant in list.slice(0, plan.most + 16):
		if row is not Array or row.size() < 6 or row[0] is not int or row[1] is not String or row[2] is not Vector3i or row[3] is not Vector3 or row[4] is not float or row[5] is not Dictionary:
			continue
		var id: int = row[0]
		var kind: String = row[1]
		if id <= 0 or rooms.has(id) or not row[3].is_finite() or not is_finite(row[4]):
			continue
		_next = maxi(_next, id + 1)
		if not Pieces.LIST.has(kind) or not fits_here(kind).is_empty():
			strangers.append(row)
			continue
		var grid := kind in EDGES or kind in TOPS
		if grid and (slots.has(row[2]) or not (edge_ok(row[2]) if kind in EDGES else top_ok(row[2]))):
			continue
		var room := Room.new()
		room.id = id
		room.kind = kind
		room.slot = row[2] if grid else Vector3i(-1, -1, 0)
		room.pos = Vector3.ZERO if grid else row[3]
		room.yaw = row[4]
		room.data = row[5]
		Present.meet(room.data.get("items"))
		rooms[id] = room
		if grid:
			slots[room.slot] = id
	refresh()


# ------------------------------------------------------------------ looks

func refresh() -> void:
	var solid := Merge.new()
	var glass := Merge.new()
	var top := Merge.new()
	var top_glass := Merge.new()
	var moving := CabinMoves.Parts.new()
	var bulbs := Merge.new()
	var steam := CabinMoves.Parts.new()
	_walls.clear()
	_things.clear()
	for light: OmniLight3D in _lights:
		light.queue_free()
	_lights.clear()
	_roofs = 0
	roof_cells = 0
	beds = 0
	sign_id = 0
	changes += 1
	for room: Room in rooms.values():
		if room.kind in TOPS:
			_draw(room, top, top_glass, moving, bulbs, steam)
			_roofs += 1
			roof_cells |= 1 << (room.slot.y * COLS + room.slot.x)
			continue
		_draw(room, solid, glass, moving, bulbs, steam)
		if room.kind == "bed":
			beds += 1
		elif room.kind == CafeData.SIGN:
			sign_id = room.id
	awning = AfloatLooks.shade(self) if sign_id > 0 else 0
	roof_cells |= awning
	_solid.mesh = solid.commit()
	_glass.mesh = glass.commit()
	_moving.mesh = moving.commit()
	_bulbs.mesh = bulbs.commit()
	_steam.mesh = steam.commit()
	var roof := top.commit()
	var boards := roof.get_surface_count() if roof != null else 0
	_roof.mesh = top_glass.commit(roof)
	for i in boards:
		_roof.set_surface_override_material(i, _solid.material_override)
	if _roof.mesh != null and _roof.mesh.get_surface_count() > boards:
		_roof.set_surface_override_material(boards, _glass_mat)
	ship.yard.things.refit(ship)
	GiftsAboard.show(self)


func _draw(room: Room, solid: Merge, glass: Merge, moving: CabinMoves.Parts, bulbs: Merge, steam: CabinMoves.Parts) -> void:
	var kind := room.kind
	if kind in EDGES:
		var mid := edge_mid(room.slot)
		var xform := Transform3D(Basis(Vector3.UP, edge_yaw(room.slot)) * Basis.from_scale(EDGE_LOOK), mid)
		solid.add(Pieces.plain(kind), xform)
		match kind:
			"window":
				glass.add(Pieces.plain("window_pane"), xform)
			"round_window", "glass_wall":
				glass.add(Homely._cached(kind + "_pane", func(k: MeshKit) -> void: Homely._glass_panels(k, kind)), xform)
			"door":
				var open: bool = room.data.get("open", false)
				solid.add(Pieces.plain("door_leaf"), xform * Transform3D(Basis(Vector3.UP, 1.75 if open else 0.0), Vector3(-0.62, 0, 0)))
		var along := Basis(Vector3.UP, edge_yaw(room.slot)) * Vector3.RIGHT * CELL * 0.5
		var a := Vector2(mid.x - along.x, mid.z - along.z)
		var b := Vector2(mid.x + along.x, mid.z + along.z)
		if kind == "door" and not room.data.get("open", false):
			_walls.append([a, b])
		elif kind == "door":
			var gap := (b - a).normalized() * (CELL * 0.5 - DOOR_GAP)
			_walls.append([a, a + gap])
			_walls.append([b - gap, b])
		else:
			_walls.append([a, b])
		return
	if kind in TOPS:
		var mask := _roof_mask(room.slot)
		var xform := Transform3D(Basis.from_scale(ROOF_LOOK), cell_mid(room.slot) + Vector3.UP * TALL)
		if kind == "skylight":
			solid.add(Homely._cached("roof_frame_%d" % mask, func(k: MeshKit) -> void: Homely._skylight(k, mask, false)), xform)
			glass.add(Homely._cached("roof_glass_%d" % mask, func(k: MeshKit) -> void: Homely._skylight(k, mask, true)), xform)
		else:
			solid.add(Pieces.roof(mask), xform)
		return
	if kind == CosyCorner.LIGHTS:
		ShipLights.draw(self, room, solid, bulbs)
		return
	var turn := pose(room)
	var alive := CocoThings.lives_in(plan, kind)
	# Whatever of it moves goes into a mesh of its own, the rest stands still in the big one.
	var rest := CabinMoves.draw(room, turn, _air(room), moving, bulbs, steam)
	if rest != null:
		solid.add(rest, turn)
	elif not GiftThings.own_look(kind):
		solid.add(CocoThings.still(kind) if alive else Pieces.sample(kind), turn)
	GiftThings.aboard(room, solid, glass, turn)       # what hangs on the winter tree, the record on its plate
	var info: Dictionary = Pieces.LIST[kind]
	if LIGHTS.has(kind):
		var bulb: Array = LIGHTS[kind]
		if room.data.get("on", bulb[4]) and _lights.size() < MOST_LIGHTS:
			_shine([turn * (bulb[0] as Vector3)] + bulb.slice(1), kind == "garden_light")      # that one sleeps by day
	elif info.has("light") and not alive and _lights.size() < MOST_LIGHTS:
		_shine([turn * Vector3(0, info.light.height, 0), Color.from_string(info.light.color, Color("ffcf87")), info.light.reach, info.light.energy])
	if on_floor(kind) and not info.get("flat", false) and not info.get("small", false):
		var size := Base.size_of(kind, room.data)
		_things.append([Vector2(room.pos.x, room.pos.z), room.yaw, Vector2(size.x, size.z) * 0.5])


## `bulb` is where, the colour, reach and strength. `dusk`: only when it's dark, see CabinMoves.tick.
func _shine(bulb: Array, dusk := false) -> void:
	var light := OmniLight3D.new()
	light.position = bulb[0]
	light.light_color = bulb[1]
	light.omni_range = bulb[2]
	light.light_energy = bulb[3] * (0.62 if plan.round else 1.0)     # white walls all round
	light.distance_fade_enabled = true
	light.distance_fade_begin = 40.0
	light.distance_fade_length = 12.0
	if dusk:
		light.set_meta("dusk", light.light_energy)
		light.light_energy *= CabinMoves.dusk(plan.round)
	_root.add_child(light)
	_lights.append(light)


## How a piece stands or hangs in the ship's space.
func pose(room: Room) -> Transform3D:
	return ShipWalls.stand(plan, room.kind, room.pos, room.yaw) if ShipWalls.hangs(room.kind) else Transform3D(Basis(Vector3.UP, room.yaw), room.pos)


## How much of the wind gets to a piece: none in the Coconut, a breath in a cabin, all of it on deck.
func _air(room: Room) -> float:
	if plan.round:
		return 0.0
	var cell := Vector3i(floori((room.pos.x + CELL) / CELL), floori((room.pos.z - FRONT) / CELL), 1)
	return CabinMoves.UNDER_ROOF if slots.has(cell) else 1.0


## Same as at home: a roof slopes down at open sides and runs on into the next one.
func _roof_mask(cell: Vector3i) -> int:
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]
	var mask := 0
	for d in 4:
		var side := Vector3i(cell.x + dirs[d].x, cell.y + dirs[d].y, 1)
		if slots.has(side):
			mask |= 1 << d
		var next := dirs[(d + 1) % 4]
		if slots.has(Vector3i(side.x + next.x, side.y + next.y, 1)):
			mask |= 16 << d
	return mask


## While the boat grows in the yard, its fittings grow with it.
static func building(model: Dictionary, cut: float, finished: bool) -> void:
	for part: String in ["trim", "wheel", "paddle", "flag"]:
		var mesh: MeshInstance3D = model[part]
		mesh.set_instance_shader_parameter("cut", cut - mesh.position.y)
	model.flag.visible = finished


# ------------------------------------------------------------------ walking, aiming, rain

## A step on the boards from `from` to `to`, stopped by walls and furniture.
func walk(from: Vector3, to: Vector3) -> Vector3:
	if (_walls.is_empty() and _things.is_empty()) or to.y > plan.floor_y + TALL:
		return to
	var at := Vector2(to.x, to.z)
	var was := Vector2(from.x, from.z)
	if not _blocked(at) or _blocked(was):
		return to
	if not _blocked(Vector2(to.x, from.z)):
		return Vector3(to.x, to.y, from.z)
	if not _blocked(Vector2(from.x, to.z)):
		return Vector3(from.x, to.y, to.z)
	return Vector3(from.x, to.y, from.z)


func _blocked(p: Vector2) -> bool:
	for wall: Array in _walls:
		if Geometry2D.get_closest_point_to_segment(p, wall[0], wall[1]).distance_squared_to(p) < FEET * FEET:
			return true
	for thing: Array in _things:
		var d := Vector3(p.x - thing[0].x, 0, p.y - thing[0].y).rotated(Vector3.UP, -thing[1])
		if absf(d.x) < thing[2].x + FEET * 0.5 and absf(d.z) < thing[2].y + FEET * 0.5:
			return true
	return false


func has_roof() -> bool:
	return _roofs > 0 or plan.round or awning > 0


## The roofs sit between the high chair and the bow, so whoever steers sees through them.
## Only on their own screen: everybody else sees the roofs as they are.
func helm_view(delta: float) -> void:
	var me := ship.yard.world.me
	var steering := (_roofs > 0 or awning > 0) and Net.active and me != null and not me.deck.up and ship.rider(Net.my_id()) == 0
	var want := HELM_SEE if steering else 0.0
	if _roof.transparency != want:
		_roof.transparency = move_toward(_roof.transparency, want, delta * 1.8)


func see_through() -> float:
	return _roof.transparency


func helm_lift() -> float:
	return HELM_LIFT if _roofs > 0 or awning > 0 else 0.0


## Is this spot in the boat's space under a roof?
func roofed(at: Vector3) -> bool:
	if plan.round:
		return CocoHull.out(at) < 1.0 and at.y < CocoHull.DECK - 0.1
	if at.y < WillowModel.DECK_Y - 0.6 or at.y > WillowModel.DECK_Y + TALL + 0.4:
		return false
	var cell := Vector3i(floori((at.x + CELL) / CELL), floori((at.z - FRONT) / CELL), 1)
	return top_ok(cell) and (slots.has(cell) or awning >> (cell.y * COLS + cell.x) & 1 == 1)


## The piece a ray in the boat's space meets first: [id, distance], id 0 for none.
func aimed(from: Vector3, look: Vector3, reach: float) -> Array:
	var best := reach
	var hit := 0
	for room: Room in rooms.values():
		var box := _box(room)
		var t := _ray_box(from, look, box[0], box[1]) if room.kind != CosyCorner.LIGHTS else ShipLights.ray(self, room, from, look)
		if t >= 0.0 and t < best:
			best = t
			hit = room.id
	return [hit, best]


func _box(room: Room) -> Array:
	if room.kind in EDGES:
		var high := 1.0 if room.kind in LOW else TALL
		return [Transform3D(Basis(Vector3.UP, edge_yaw(room.slot)), edge_mid(room.slot) + Vector3.UP * high * 0.5), Vector3(CELL * 0.5, high * 0.5, 0.1)]
	if room.kind in TOPS:
		return [Transform3D(Basis.IDENTITY, cell_mid(room.slot) + Vector3.UP * (TALL + 0.3)), Vector3(CELL * 0.5, 0.35, CELL * 0.5)]
	var size := Base.size_of(room.kind, room.data).max(Vector3(0.2, 0.2, 0.2))
	return [pose(room) * Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5), size * 0.5]


static func _ray_box(from: Vector3, look: Vector3, xform: Transform3D, half: Vector3) -> float:
	var inv := xform.affine_inverse()
	var o := inv * from
	var d := inv.basis * look
	var near := -INF
	var far := INF
	for axis in 3:
		if absf(d[axis]) < 0.00001:
			if absf(o[axis]) > half[axis]:
				return -1.0
			continue
		var t0 := (-half[axis] - o[axis]) / d[axis]
		var t1 := (half[axis] - o[axis]) / d[axis]
		near = maxf(near, minf(t0, t1))
		far = minf(far, maxf(t0, t1))
	# From inside a piece we look out of it, not at it.
	if near > far or near < 0.0:
		return -1.0
	return near


## The Willow's hull for sweeping: wide and rounded, the paddle wheel included.
static func hull_query(boat: Ship, at: Vector3, heading: float) -> PhysicsShapeQueryParameters3D:
	if _hull == null:
		_hull = ConvexPolygonShape3D.new()
		var points := PackedVector3Array()
		for y: float in [-0.45, 0.9]:
			for p: Vector2 in [Vector2(2.0, -2.6), Vector2(1.1, -3.72), Vector2(2.0, 2.8), Vector2(1.3, 3.7), Vector2(0.9, 4.4)]:
				points.append(Vector3(p.x, y, p.y))
				points.append(Vector3(-p.x, y, p.y))
		_hull.points = points
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = _hull
	var still := boat.yard.world.caves.air_line(at)
	query.transform = Transform3D(Basis(Vector3.UP, boat.rotation.y if is_inf(heading) else heading), Vector3(at.x, 0.0 if is_nan(still) else still, at.z))
	query.collision_mask = World.SOLID
	return query
