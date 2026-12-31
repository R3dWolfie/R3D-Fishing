class_name ReefLife
extends Node3D
## What happens in and around the rooms under water: lamps that burn brighter on sparks,
## fish at the windows and the feeder, bubbles, soft creaks, the way home, and the bell.
## Nothing here moves by script but a bell on its way; the rest is shaders on the clock.

const SKIN := -0.9                 # as high as a visiting fish may keep: it bobs, and so do the waves
const SEE := 60.0                  # how far away fish and bubbles are worth drawing
const GUESTS := 150
const BUBBLES := 90
const HALOS := 260
const HALO_SEE := 150.0
const DIM := 0.82                  # lamps without sparks
const BRIGHT := 1.6
const FEED_REACH := 12.0
const CHUNK := 6                   # cells along one block of rooms
const PALETTE := [Color("f2a65a"), Color("f6d06a"), Color("7fc7c4"), Color("e8806a"), Color("b7a2dc"), Color("9fd08a")]

var base: Base
var lofts := {}                   # the air over a dome's floor: cell -> dome
var ride := 0                     # the bell we sit in, 0 for none
var ways := ReefWays.new()
var sea := ReefClear.new()        # keeps plants and fish out of the rooms
var doors: Array[Base.Piece] = []
var chutes: Array[Base.Piece] = []
var _seat := 0.0
var _dirty := true
var _ways: Array = []             # [where, "your sea door", room cell]
var _homes := {}                  # room cell -> has it a way in
var _tick := 0.0
var _slow := 0.0
var _turn := 0                    # which rooms get their lamps looked at next
var _bright := {}                 # room or edge piece -> on sparks
var _fish: MultiMeshInstance3D
var _air: MultiMeshInstance3D
var _halo: MultiMeshInstance3D
var _growth: Array[MultiMeshInstance3D] = []
var _mobiles: MultiMeshInstance3D
var _seen_from := Vector3.INF
var _indoors := false
var _night := false
var _moving := {}                 # bells on their way
var _creak := 20.0
var _layout := 0                  # goes up with every change, so lists know they're old
var _seat_piece := 0
var _blocks := {}                 # stretch of sea -> Block
var _block_of := {}               # room -> the block it's drawn in
var _lit: Array[Base.Piece] = []  # rooms and doors with lamps
var _things := {}                 # cell -> what stands in it, for the corners


func _ready() -> void:
	ways.life = self
	sea.base = base
	for field: Array in base.world.scenery.sea_fields:
		sea.add_field(field[0], field[1], field[2], field[3])
	if DisplayServer.get_name() == "headless":
		return
	_fish = _many(ReefLife._guest_mesh(), GUESTS, preload("res://shaders/reef_guest.gdshader"), true)
	var ball := Soft.new()
	ball.ball(Vector3.ZERO, Vector3.ONE, Color.WHITE, Basis.IDENTITY, 6)
	_air = _many(ball.commit(), BUBBLES, preload("res://shaders/reef_bubbles.gdshader"), false)
	_air.material_override.render_priority = Undersea.AFTER
	var card := QuadMesh.new()
	card.size = Vector2(2, 2)
	_halo = _many(card, HALOS, preload("res://shaders/reef_halo.gdshader"), false)
	_halo.material_override.render_priority = 3          # over the underside of the waves, which is drawn late
	_mobiles = _many(ReefLooks.mobile(), 40, preload("res://shaders/reef_hang.gdshader"), false)
	for kind in 4:
		_growth.append(_many(ReefGarden.sprout(kind), ReefGarden.MANY, preload("res://shaders/reef_growth.gdshader"), false))


func _many(mesh: Mesh, count: int, shader: Shader, colours: bool) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = colours
	mm.mesh = mesh
	mm.instance_count = count
	mm.visible_instance_count = 0
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	var mat := ShaderMaterial.new()
	mat.shader = shader
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-600, -210, -600), Vector3(1200, 220, 1200))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	node.hide()
	add_child(node)
	return node


## Plump, with a round tail and a surprised eye. White gets the colour of each fish.
static func _guest_mesh() -> ArrayMesh:
	var s := Soft.new()
	s.ball(Vector3.ZERO, Vector3(0.20, 0.27, 0.36), Color.WHITE, Basis.IDENTITY, 8)
	s.ball(Vector3(0, -0.09, -0.04), Vector3(0.18, 0.2, 0.29), Color("fff3dc"), Basis.IDENTITY, 7)
	s.drop(Vector3(0, 0, 0.62), Vector3(0, 0.02, 0.26), 0.05, 0.26, Color(0.86, 0.86, 0.86), true, Vector3.UP)
	s.drop(Vector3(0, 0.36, 0.12), Vector3(0, 0.16, -0.06), 0.035, 0.15, Color(0.86, 0.86, 0.86), true, Vector3.FORWARD)
	for x: float in [-1.0, 1.0]:
		s.ball(Vector3(x * 0.145, 0.07, -0.21), Vector3(0.05, 0.075, 0.07), Color.WHITE, Basis.IDENTITY, 6)
		s.ball(Vector3(x * 0.175, 0.07, -0.235), Vector3(0.032, 0.048, 0.045), Color("2a2233"), Basis.IDENTITY, 6)
		s.drop(Vector3(x * 0.34, -0.1, 0.08), Vector3(x * 0.15, -0.05, -0.04), 0.09, 0.025, Color(0.86, 0.86, 0.86), true, Vector3.UP)
	return s.commit()


func clear() -> void:
	lofts.clear()
	_things.clear()
	sea.clear()
	_block_of.clear()
	for block: Block in _blocks.values():
		block.free_all()
	_blocks.clear()
	_ways.clear()
	_homes.clear()
	_bright.clear()
	_moving.clear()
	doors.clear()
	chutes.clear()
	ways.clear()
	ride = 0
	_seat_piece = 0
	_dirty = true
	_seen_from = Vector3.INF


## Something was built or taken down.
func touch() -> void:
	_dirty = true
	_layout += 1
	_seen_from = Vector3.INF
	sea.touch()


# ------------------------------------------------------------------ drawing rooms together

## All rooms in a stretch of sea in two meshes: what's solid and what's glass. Nothing of
## a room but its solid parts and some lamps is a node of its own.
class Block:
	var solid := MeshInstance3D.new()
	var glass := MeshInstance3D.new()
	var rooms := {}               # piece id -> [[mesh, transform, ports, dome], ...]
	var own := {}                 # piece id -> [paint, lamps]
	var dirty := true

	func free_all() -> void:
		solid.queue_free()
		glass.queue_free()

	func build() -> void:
		dirty = false
		for see: bool in [false, true]:
			var verts := PackedVector3Array()
			var norms := PackedVector3Array()
			var cols := PackedColorArray()
			var mine := PackedColorArray()        # paint, lamps, ports, dome: four floats a corner
			for id: int in rooms:
				for part: Array in rooms[id]:
					if (int(part[2]) >= 0) != see:
						continue
					var shape: Array = ReefLooks.arrays(part[0])
					var at: Transform3D = part[1]
					verts.append_array(at * (shape[0] as PackedVector3Array))
					norms.append_array(Transform3D(at.basis.inverse().transposed(), Vector3.ZERO) * (shape[1] as PackedVector3Array))
					cols.append_array(shape[2])
					var fill := PackedColorArray()
					fill.resize(shape[0].size())
					var coat: Array = own[id]
					fill.fill(Color(coat[0] if part[4] else 0.0, coat[1], maxf(0.0, part[2]) if see else (coat[2] if part[4] else 0.0), float(part[3])))
					mine.append_array(fill)
					if see:
						# The glass wants to know where in its room it is, to leave holes.
						var here := PackedVector3Array(shape[0])
						spots.append_array(here)
			var node := glass if see else solid
			node.mesh = null
			if verts.is_empty():
				continue
			var arrays := []
			arrays.resize(Mesh.ARRAY_MAX)
			arrays[Mesh.ARRAY_VERTEX] = verts
			arrays[Mesh.ARRAY_NORMAL] = norms
			arrays[Mesh.ARRAY_COLOR] = cols
			arrays[Mesh.ARRAY_CUSTOM0] = mine.to_byte_array().to_float32_array()
			var flags := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
			if see:
				arrays[Mesh.ARRAY_CUSTOM1] = spots.to_byte_array().to_float32_array()
				flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
				spots = PackedVector3Array()
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
			node.mesh = mesh

	var spots := PackedVector3Array()


func shells(p: Base.Piece) -> void:
	sea.feet[p.id] = p.parts.get("feet", [])
	sea.touch()
	if Net.dedicated:
		return
	var c := p.cell
	var key := Vector3i(floori(float(c.x) / CHUNK), floori(float(c.y) / 3.0), floori(float(c.z) / CHUNK))
	var block: Block = _blocks.get(key)
	if block == null:
		block = Block.new()
		for node: MeshInstance3D in [block.solid, block.glass]:
			node.material_override = ReefLooks.many(node == block.glass)
			Settings.draw_until(node, 260.0)
			add_child(node)
		block.glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_blocks[key] = block
	var home := Pieces.center(c)
	var list: Array = []
	for part: Array in p.parts.shell:
		var at: Transform3D = part[1]
		at.origin += home
		list.append([part[0], at, part[2], part[3], part[4]])
	p.parts["glowing"] = glow(p.id)
	block.rooms[p.id] = list
	block.own[p.id] = _coat(p)
	_block_of[p.id] = key
	_spoil(block)


func _spoil(block: Block) -> void:
	block.dirty = true


## How much of a lamp's light is left beside the sun that comes down to it. With both at full
## a white rabbit was only a white spot.
static func daytime(high: float) -> float:
	return lerpf(1.0, 0.35, clampf(Clock.sun() * exp(high * 0.025), 0.0, 1.0))


## How bright the lamps of a room are, also of one that is just being drawn again.
func glow(id: int) -> float:
	return BRIGHT if _bright.get(id, false) else DIM


## [paint, how bright its lamps are, trim paint]
static func _coat(p: Base.Piece) -> Array:
	return [float(int(p.data.get("paint", -1)) + 1), float(p.parts.get("glowing", DIM)), float(int(p.data.get("paint_trim", -1)) + 1)]


func _forget_shell(id: int) -> void:
	if not _block_of.has(id):
		return
	var key: Vector3i = _block_of[id]
	_block_of.erase(id)
	var block: Block = _blocks[key]
	block.rooms.erase(id)
	block.own.erase(id)
	if block.rooms.is_empty():
		block.free_all()
		_blocks.erase(key)
	else:
		_spoil(block)


## Paint and lamps are numbers that go with each room.
func tint(p: Base.Piece) -> void:
	if not _block_of.has(p.id):
		return
	var block: Block = _blocks[_block_of[p.id]]
	var now := _coat(p)
	if block.own.get(p.id) != now:
		block.own[p.id] = now
		_spoil(block)


func draw_now() -> void:
	for block: Block in _blocks.values():
		if block.dirty:
			block.build()


## Something was put down or taken away. Round corners make room for furniture.
func placed(p: Base.Piece) -> void:
	touch()
	if Pieces.LIST[p.kind].slot == "free":
		_things.get_or_add(Pieces.cell_of(p.pos + Vector3.UP * 0.2), []).append(p)


func taken(p: Base.Piece) -> void:
	touch()
	if Pieces.LIST[p.kind].slot == "free":
		var c := Pieces.cell_of(p.pos + Vector3.UP * 0.2)
		if _things.has(c):
			_things[c].erase(p)
			if _things[c].is_empty():
				_things.erase(c)
		settle(p)
	_bright.erase(p.id)
	_forget_shell(p.id)


## Draws the pod round a piece of furniture again when a corner has to change for it.
func settle(p: Base.Piece) -> void:
	if Pieces.LIST[p.kind].slot != "free":
		return
	var c := Pieces.cell_of(p.pos + Vector3.UP * 0.2)
	if base.rooms.get(c, "") == ReefHome.TUNNEL:          # shells and corals make room as well
		var hall := base.piece_in(Base.key(c, 1))
		if hall != null and hall.node != null and hall.parts.get("bare", false) != crowded(c):
			base._model(hall)
		return
	if p.kind == CafeLoft.KIND and base.rooms.get(c, "") == ReefHome.DOME:
		var dome := base.piece_in(Base.key(c, 1))
		if dome != null and dome.node != null and dome.parts.get("balcony", false) != balcony_in(dome):
			base._model(dome)
		return
	if base.rooms.get(c, "") != ReefHome.POD:
		return
	var pod := base.piece_in(Base.key(c, 1))
	if pod != null and pod.node != null and int(pod.parts.get("tight", 0)) != corners(c):
		base._model(pod)


## Does any furniture stand in this cell?
func crowded(c: Vector3i) -> bool:
	return _things.get(c, []).any(func(p: Base.Piece) -> bool:
		var info: Dictionary = Pieces.LIST[p.kind]
		return not info.get("flat", false) and not info.get("small", false) and not RoomFurniture.mounted(p.kind) and p.kind != GrandData.CHANDELIER)


## Does a balcony stand in this dome?
func balcony_in(dome: Base.Piece) -> bool:
	return _things.get(dome.cell, []).any(func(p: Base.Piece) -> bool: return p.kind == CafeLoft.KIND)


## Nothing standing where a ladder would come through?
func free_middle(c: Vector3i) -> bool:
	var middle := Pieces.center(c)
	for p: Base.Piece in _things.get(c, []):
		if not Pieces.LIST[p.kind].get("flat", false) and Vector2(p.pos.x - middle.x, p.pos.z - middle.z).length() < 1.3:
			return false
	return true


## Which corners of a cell something stands in, further out than a round one would allow.
func corners(c: Vector3i) -> int:
	var out := 0
	var middle := Pieces.center(c)
	var inner := ReefShape.HALF - ReefShape.CORNER
	for p: Base.Piece in _things.get(c, []):
		var info: Dictionary = Pieces.LIST[p.kind]
		if info.get("flat", false) or not info.has("size"):
			continue
		var half := Base.size_of(p.kind, p.data) * 0.5
		var turn := Basis(Vector3.UP, p.yaw)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var at := p.pos - middle + turn * Vector3(half.x * corner.x, 0, half.z * corner.y)
			if absf(at.x) <= inner or absf(at.z) <= inner:
				continue
			if Vector2(absf(at.x) - inner, absf(at.z) - inner).length() > ReefShape.CORNER - 0.04:
				out |= 1 << (0 if at.x > 0.0 and at.z > 0.0 else (1 if at.z > 0.0 else (2 if at.x < 0.0 else 3)))
	return out


# ------------------------------------------------------------------ rooms

func room_added(p: Base.Piece) -> void:
	for c in ReefRooms.cells(p.kind, p.cell):
		if c.y == p.cell.y:
			base.rooms[c] = p.kind
		else:
			lofts[c] = p.id
		if p.kind != "dug":
			sea.room(c, true)
	touch()


func room_removed(p: Base.Piece) -> void:
	for c in ReefRooms.cells(p.kind, p.cell):
		base.rooms.erase(c)
		lofts.erase(c)
		if p.kind != "dug":
			sea.room(c, false)
	_bright.erase(p.id)
	sea.feet.erase(p.id)
	touch()


## Looking out through glass from here?
func behind_glass(at: Vector3) -> bool:
	var c := Pieces.cell_of(at)
	return base.is_pod(c) or lofts.has(c)


## Rooms set into the sand: the ground is left out where they stand, and plants under them.
func sink(p: Base.Piece, columns: Dictionary, floors: Image) -> void:
	var y := Pieces.level_y(p.cell.y)
	for c in ReefRooms.cells(p.kind, p.cell):
		if c.y != p.cell.y:
			continue
		var at := Pieces.center(c)
		var spot := Vector2i(c.x + 168, c.z + 168)
		if absf(base.world.terrain.height(at.x, at.z) - y) < 2.5:
			floors.set_pixelv(spot, Color(y, 0, 0))
		if not base.world.caves.is_inside(at + Vector3(0, 1, 0)) and base._ground_max(at, 1.48) > y - 0.14:
			base.cleared[c] = true
			columns.get_or_add(spot, []).append(c.y)


# ------------------------------------------------------------------ the way in

func _look_round() -> void:
	_dirty = false
	_ways.clear()
	_homes.clear()
	_lit.clear()
	doors.clear()
	chutes.clear()
	for p: Base.Piece in base.pieces.values():
		if ReefHome.is_room(p.kind) or p.kind in ReefHome.SKINS:
			_lit.append(p)
		match p.kind:
			"hatch", ShipDock.POOL:
				if base.is_pod(p.cell) and not base.is_room(p.cell - ReefRooms.UP) and base.is_wet(p.at() - Vector3.UP * 0.8):
					_ways.append([p.at() - Vector3.UP * 0.6, "your pool", p.cell])
				elif not base.is_room(p.cell) and base.is_pod(p.cell - ReefRooms.UP):
					_ways.append([p.at() + Vector3.UP, "your hatch", p.cell - ReefRooms.UP])
			ReefHome.DOOR, ReefHome.CHUTE:
				if p.kind == ReefHome.DOOR:
					doors.append(p)
				else:
					chutes.append(p)
				var k := Base.slot_key(p.kind, p.cell, p.dir)
				var a := Vector3i(k.x, k.y, k.z)
				var b := a + (Vector3i(1, 0, 0) if k.w == 2 else Vector3i(0, 0, 1))
				var room := a if base.is_room(a) else b
				var out := (Pieces.center(b) - Pieces.center(a)).normalized() * (1.0 if room == a else -1.0)
				_ways.append([Base._edge_mid(k) + Vector3.UP + out * (ReefWays.LONG if p.kind == ReefHome.CHUTE else 0.0), "your chute" if p.kind == ReefHome.CHUTE else "your sea door", room])
			ReefHome.POD:
				if p.parts.has("lid"):
					_ways.append([p.at() + Vector3.UP * 3.0, "your lid", p.cell])
	# Rooms that hang together share their ways in.
	var todo: Array[Vector3i] = []
	for way: Array in _ways:
		if not _homes.has(way[2]):
			_homes[way[2]] = true
			todo.append(way[2])
	for c: Vector3i in base.rooms:
		if base.rooms[c] == "dug" and not _homes.has(c):
			for d in 4:
				if not base.is_room(c + Pieces.DIRS[d]) and base.side_open(c, d):
					_homes[c] = true
					todo.append(c)
					break
	while not todo.is_empty():
		var c: Vector3i = todo.pop_back()
		var near: Array[Vector3i] = []
		for d in 4:
			near.append(c + Pieces.DIRS[d])
		if ReefRooms.way_down(base, c):
			near.append(c - ReefRooms.UP)
		if ReefRooms.way_up(base, c):
			near.append(c + ReefRooms.UP)
		for n in near:
			if base.is_room(n) and not _homes.has(n):
				_homes[n] = true
				todo.append(n)
	if Net.dedicated:
		return
	for p: Base.Piece in base.pieces.values():
		if p.kind == ReefHome.LANTERN and p.parts.has("float"):
			var far := nearest_way(p.pos + Vector3.UP * 2.0)
			p.parts.float.set_instance_shader_parameter("home", far[0].distance_to(p.pos) if not far.is_empty() else -1.0)


## [where, what it's called, room] of the closest way in, or [].
func nearest_way(at: Vector3, reach := 2000.0) -> Array:
	if _dirty:
		_look_round()
	var best: Array = []
	var closest := reach
	for way: Array in _ways:
		var far := at.distance_to(way[0])
		if far < closest and way[0].y < -0.8:
			closest = far
			best = way
	return best


func can_get_in(c: Vector3i) -> bool:
	if _dirty:
		_look_round()
	return _homes.has(c)


## Where the compass shows home, for a diver and for whoever steers a submarine.
func mark(me: Player) -> Vector3:
	var ship := me.boat()
	if not me.under and (ship == null or not ship.dives()):
		return Vector3.INF
	var way := nearest_way(me.global_position)
	return way[0] if not way.is_empty() else Vector3.INF


static func side_name(from: Vector3, to: Vector3) -> String:
	var a := atan2(to.x - from.x, from.z - to.z)
	return ["north", "north east", "east", "south east", "south", "south west", "west", "north west"][posmod(roundi(a / (PI / 4)), 8)]


func lantern_words(p: Base.Piece) -> String:
	var way := nearest_way(p.pos + Vector3.UP * 2.0)
	if way.is_empty():
		return "Home lantern. It shines the way once a room has a sea door or a pool"
	return "%s %s, %d m %s" % [Pieces.LIST[p.kind].name + ":", str(way[1]), roundi(p.pos.distance_to(way[0])), side_name(p.pos, way[0])]


# ------------------------------------------------------------------ sparks, fish and sounds

func on_sparks(id: int) -> bool:
	return _bright.get(id, false)


## A room on sparks fills a diver's tank twice as fast.
func air_pace(me: Player) -> float:
	var c := Pieces.cell_of(me.global_position + Vector3.UP * 0.2)
	return 2.0 if base.rooms.has(c) and on_sparks(base.slots.get(Base.key(c, 1), 0)) else 1.0


## A room is lit by any grid with sparks in it that reaches as far as a lamp would.
func _served(at: Vector3, own: int) -> bool:
	var power := base.power
	if power._grid_of.has(own):       # rooms pass sparks on themselves
		var mine: Variant = power._totals.get(power._grid_of[own].id)
		return mine != null and (float(mine[0]) > 0.0 or float(mine[2]) > 0.5)
	for id: int in power._grid_of:
		var p: Base.Piece = power.devices.get(id)
		if p == null or p.at().distance_squared_to(at) > Power.REACH * Power.REACH:
			continue
		var sums: Variant = power._totals.get(power._grid_of[id].id)
		if sums != null and (float(sums[0]) > 0.0 or float(sums[2]) > 0.5):
			return true
	return false


func _lamps() -> void:
	if _dirty:
		_look_round()
	var list := _lit
	if list.is_empty():
		return
	for i in mini(32, list.size()):
		_turn = (_turn + 1) % list.size()
		var p: Base.Piece = list[_turn]
		var at := p.at() if Pieces.LIST[p.kind].slot != "edge" else Base._edge_mid(Base.slot_key(p.kind, p.cell, p.dir))
		_bright[p.id] = _served(at + Vector3.UP, p.id)


func _process(delta: float) -> void:
	sea.refresh()
	draw_now()
	for id: int in _moving.keys():
		_place_bell(id)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.25
	var me := base.world.me
	if me == null or Net.dedicated:
		return
	if _seat_piece != 0 and (not me.sitting or not base.pieces.has(_seat_piece)):
		if me.sitting:
			me.stand_up()
		_seat_piece = 0
	_slow -= 0.25
	if _slow <= 0.0:
		_slow = 1.0
		_lamps()
	for id: int in _bright:
		var p: Base.Piece = base.pieces.get(id)
		if p == null:
			continue
		var share := glow(id)
		var by_day := daytime(p.at().y)
		if absf(float(p.parts.get("glowing", 0.0)) - share) < 0.01 and absf(float(p.parts.get("by_day", -1.0)) - by_day) < 0.03:
			continue
		p.parts["by_day"] = by_day
		# Rooms change in one go: their light is part of the mesh.
		var now := share
		p.parts["glowing"] = now
		for light: OmniLight3D in p.parts.get("reef_lights", []):
			light.light_energy = float(light.get_meta("full", 1.0)) * now * by_day
		tint(p)
		for mi: Node in p.node.get_children():
			if mi.has_meta("reef_shell"):
				(mi as MeshInstance3D).set_instance_shader_parameter("lamps", now)
	if _fish == null:
		return
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	# Past an inner corner you see the outer side of the glass: no bright edge from in here.
	var inside := base.rooms.has(Pieces.cell_of(eye.global_position))
	if inside != _indoors:
		_indoors = inside
		for glass: ShaderMaterial in [ReefLooks.many(true), ReefLooks.glass()]:
			glass.set_shader_parameter("indoors", float(inside))
	var night := Clock.sun() < 0.02
	if eye.global_position.distance_to(_seen_from) > 14.0 or night != _night:
		_night = night
		_seen_from = eye.global_position
		_invite(eye.global_position)
	_listen(me)


## Who comes: more of them after dark, when the windows shine, and a crowd round food.
func _invite(eye: Vector3) -> void:
	if _dirty:
		_look_round()
	var fish := _fish.multimesh
	var air := _air.multimesh
	var n := 0
	var b := 0
	if eye.y < 6.0:
		var near: Array = []
		for p: Base.Piece in base.pieces.values():
			if (ReefHome.is_room(p.kind) or p.kind in [ReefHome.WINDOW, ReefHome.FEEDER]):
				var far := p.at().distance_to(eye)
				if far < SEE:
					near.append([far, p])
		near.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
		for entry: Array in near:
			var p: Base.Piece = entry[1]
			var rng := RandomNumberGenerator.new()
			rng.seed = p.id * 77 + 5
			if p.kind == ReefHome.FEEDER:
				if float(p.data.get("food", 0.0)) > 0.0:
					var wide := 2.6
					while wide > 0.7 and not sea.free_ball(p.pos + Vector3.UP * 1.5, wide):
						wide -= 0.3
					for i in 26:
						n = _guest(n, Transform3D(Basis.IDENTITY, p.pos + Vector3.UP * 1.4), Color(rng.randf(), rng.randf_range(0.5, maxf(0.7, wide - 0.3)), 1.0, rng.randf_range(0.35, 0.62)), rng)
				continue
			if p.kind == ReefHome.WINDOW:
				var out := ReefFittings.outward(base, p)
				var at := p.node.global_transform * Vector3(0, 1.25, out * (ReefFittings.BUBBLE + 0.55))
				var count := 5 if _night else 4
				for i in count:
					# Each has its own bit of the view, so they don't swim through each other.
					var spread := p.node.global_basis * Vector3((i - (count - 1) * 0.5) * 0.62, 0.42 * (i % 2) - 0.2, 0.25 * out * (i % 3))
					n = _guest(n, Transform3D(p.node.global_basis * Basis(Vector3.UP, 0.0 if out > 0.0 else PI), at + spread), Color(rng.randf(), rng.randf_range(0.15, 0.3), 0.0, rng.randf_range(0.4, 0.66)), rng)
				continue
			for d in 4:
				if p.kind == ReefHome.DOME:
					continue
				if ReefRooms.join(base, p.cell, d) != ReefRooms.Join.WALL or rng.randf() > (0.75 if _night else 0.35) + (0.3 if p.kind == ReefHome.TUNNEL else 0.0):
					continue
				var to := Vector3(Pieces.DIRS[d])
				var at := p.at() + to * 2.75 + Vector3.UP * rng.randf_range(0.9, 1.7)
				at.y = minf(at.y, SKIN)                        # a room right under the waves
				if not sea.free_ball(at + to * 1.6, 1.7):
					continue
				if base.world.ground_at(at + Vector3.UP) > at.y - 0.6:
					continue
				var pair := rng.randi_range(1, 2)
				for i in pair:
					# Two of them side by side, each with room to turn.
					var beside := Vector3(to.z, 0, to.x) * (i * 2 - 1) * 0.8 if pair == 2 else Vector3.ZERO
					var high := minf(0.55 * i, SKIN - at.y)
					n = _guest(n, Transform3D(Pieces.dir_basis((d + 2) % 4), at + beside + Vector3.UP * high), Color(rng.randf(), rng.randf_range(0.25, 0.45) if pair == 2 else rng.randf_range(0.4, 0.9), 0.0, rng.randf_range(0.35, 0.6)), rng)
			if p.kind == ReefHome.TUNNEL and Tunnel.leads(p.cell):          # and a few that swim round over it
				var over := p.at() + Vector3.UP * 5.0
				if over.y < SKIN - 0.6 and sea.free_ball(over, 1.4):
					for i in Tunnel.FISH:
						n = _guest(n, Transform3D(Basis.IDENTITY, over), Color(rng.randf(), rng.randf_range(0.9, 2.4), 1.0, rng.randf_range(0.5, 0.9)), rng)
			# One string of bubbles from the eaves of every other room.
			if p.id % 2 == 0 and b + 7 <= BUBBLES and p.at().y < -3.0:
				var side := rng.randi_range(0, 3)
				var wide := 4.6 if p.kind == ReefHome.DOME else 1.75
				var from := p.at() + Vector3(Pieces.DIRS[side]) * wide + Vector3.UP * 0.2
				var gap := rng.randf_range(7.0, 13.0)
				var rise := minf(6.0, -p.at().y - 0.4)
				while rise > 1.0 and not sea.free_ball(from + Vector3(Pieces.DIRS[side]) * 0.4 + Vector3.UP * (rise + 0.4), 0.1):
					rise -= 0.5
				if not sea.free_ball(from + Vector3(Pieces.DIRS[side]) * 0.4, 0.1):
					continue
				for i in 7:
					air.set_instance_transform(b, Transform3D(Basis.IDENTITY, from))
					air.set_instance_custom_data(b, Color(p.id + i / 7.5, gap, rise, rng.randf_range(0.035, 0.085)))
					b += 1
	_settle_round(eye)
	fish.visible_instance_count = n
	air.visible_instance_count = b
	_fish.visible = n > 0
	_air.visible = b > 0


## Corals round the rooms close by, and the glow of the ones far off.
func _settle_round(eye: Vector3) -> void:
	var counts := [0, 0, 0, 0]
	var halos := 0
	var hung := 0
	if eye.y < 8.0:
		var order := _lit.duplicate()
		order.sort_custom(func(a: Base.Piece, c: Base.Piece) -> bool: return a.at().distance_squared_to(eye) < c.at().distance_squared_to(eye))
		for p: Base.Piece in order:
			if not ReefHome.is_room(p.kind):
				continue
			var far := p.at().distance_to(eye)
			if far < HALO_SEE and halos < HALOS and p.parts.has("reef_lights"):
				var big := p.kind == ReefHome.DOME
				_halo.multimesh.set_instance_transform(halos, Transform3D(Basis.IDENTITY, p.at() + Vector3.UP * (2.2 if big else 1.3)))
				_halo.multimesh.set_instance_custom_data(halos, Color(1.0 if _bright.get(p.id, false) else 0.7, 8.5 if big else 4.4, 0, 0))
				halos += 1
			if far > SEE:
				continue
			if p.parts.has("mobile") and hung < 40 and not GrandLooks.hangs_in(base, p):
				_mobiles.multimesh.set_instance_transform(hung, Transform3D(Basis.from_scale(Vector3.ONE * float(p.parts.mobile[1])), p.at() + p.parts.mobile[0]))
				_mobiles.multimesh.set_instance_custom_data(hung, Color(fposmod(p.id * 0.37, 1.0), 0, 0, 0))
				hung += 1
			var stamp := [_layout, roundi(ReefGarden.age(p) * 24.0)]
			if p.parts.get("grown_at") != stamp:
				p.parts["grown_at"] = stamp
				p.parts["grown"] = ReefGarden.grown(base, p)
			for row: Array in p.parts.grown:
				var kind: int = row[0]
				if counts[kind] >= ReefGarden.MANY:
					continue
				var at: Transform3D = row[1]
				at.basis = at.basis.scaled_local(Vector3.ONE * float(row[2]))
				var tone: Color = row[3]
				_growth[kind].multimesh.set_instance_transform(counts[kind], at)
				_growth[kind].multimesh.set_instance_custom_data(counts[kind], tone)
				counts[kind] += 1
	_halo.multimesh.visible_instance_count = halos
	_halo.visible = halos > 0
	_mobiles.multimesh.visible_instance_count = hung
	_mobiles.visible = hung > 0
	for kind in 4:
		_growth[kind].multimesh.visible_instance_count = counts[kind]
		_growth[kind].visible = counts[kind] > 0


## A burst of bubbles where somebody goes through.
func puff(at: Vector3) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var drops := CPUParticles3D.new()
	drops.one_shot = true
	drops.explosiveness = 0.85
	drops.amount = 26
	drops.lifetime = 1.3
	drops.direction = Vector3.UP
	drops.spread = 180.0
	drops.gravity = Vector3(0, 2.4, 0)
	drops.initial_velocity_min = 0.4
	drops.initial_velocity_max = 1.9
	drops.damping_min = 0.8
	drops.damping_max = 1.4
	drops.scale_amount_min = 0.35
	drops.scale_amount_max = 1.0
	drops.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	drops.emission_sphere_radius = 0.5
	var ball := SphereMesh.new()
	ball.radius = 0.055
	ball.height = 0.11
	ball.radial_segments = 10
	ball.rings = 5
	drops.mesh = ball
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(0.82, 0.97, 0.98, 0.42)
	look.render_priority = 2             # after the sea and its haze, or they are drawn over it
	drops.material_override = look
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(drops)
	drops.global_position = at
	drops.emitting = true
	drops.finished.connect(drops.queue_free)


func _guest(n: int, at: Transform3D, data: Color, rng: RandomNumberGenerator) -> int:
	if n >= GUESTS:
		return n
	at.origin.y = minf(at.origin.y, SKIN - (0.75 if data.b > 0.5 else 0.0))       # round a feeder they go up and down more
	_fish.multimesh.set_instance_transform(n, at)
	_fish.multimesh.set_instance_custom_data(n, data)
	_fish.multimesh.set_instance_color(n, PALETTE[rng.randi() % PALETTE.size()])
	return n + 1


## Now and then the glass creaks or the water gurgles. Never the same twice in a row.
func _listen(me: Player) -> void:
	_creak -= 0.25
	if _creak > 0.0:
		return
	_creak = randf_range(17.0, 46.0)
	var eye := me.eye()
	if not behind_glass(eye) or eye.y > -2.5:
		return
	var at := eye + Vector3(randf_range(-4, 4), randf_range(0.5, 2.5), randf_range(-4, 4))
	if randf() < 0.55:
		Sfx.play_at("reef_creak", at, -13.0, randf_range(0.78, 1.15), 30.0)
	else:
		Sfx.play_at("reef_gurgle", at, -14.0, randf_range(0.8, 1.2), 30.0)


# ------------------------------------------------------------------ the feeder, on the host

func fed_near(at: Vector3) -> bool:
	for p: Base.Piece in base.pieces.values():
		if p.kind == ReefHome.FEEDER and float(p.data.get("food", 0.0)) > 0.0 and p.pos.distance_to(at) < FEED_REACH:
			return true
	return false


## True when others need to hear about it.
func eat(p: Base.Piece, seconds: float) -> bool:
	var left := float(p.data.get("food", 0.0))
	if left <= 0.0:
		return false
	var after := maxf(0.0, left - seconds / Clock.DAY)
	p.data["food"] = after
	return after == 0.0 or int(after * 8.0) != int(left * 8.0)


# ------------------------------------------------------------------ the bell

func bell_moved(p: Base.Piece) -> void:
	_moving[p.id] = true


func _place_bell(id: int) -> void:
	var p: Base.Piece = base.pieces.get(id)
	if p == null or not p.parts.has("bell"):
		_moving.erase(id)
		return
	p.parts.bell.global_position = ReefFittings.bell_at(p)
	var share := ReefFittings.ride_share(p)
	if (share >= 1.0 and p.data.get("up", false)) or (share <= 0.0 and not p.data.get("up", false)):
		_moving.erase(id)


## Everybody works out the same place from the time it left.
func host_ride(peer: int, p: Base.Piece, who: Player, with: Dictionary) -> void:
	var up: Variant = with.get("up")
	if p == null or p.kind != ReefHome.LIFT or who == null or up is not bool or who.frozen or who.asleep:
		return
	if base.power.limited(peer, "bell line", 0.5):
		return
	var share := ReefFittings.ride_share(p)
	if share > 0.0 and share < 1.0 or up == bool(p.data.get("up", false)) and p.data.has("at"):
		return
	var at := who.eye()
	var foot := p.pos + Vector3.UP * 1.4
	var head := Vector3(p.pos.x, -0.4, p.pos.z)
	if minf(at.distance_to(foot), at.distance_to(head)) > Hands.ARM + 2.0:
		return
	p.data["up"] = up
	p.data["at"] = Clock.now + (ReefFittings.BELL_WAIT if with.get("aboard", false) == true else 0.0)
	base._tell(p)


func climb_in(p: Base.Piece) -> void:
	var me := base.world.me
	ride = p.id
	_seat = -0.4
	for who: Player in base.world.players.values():
		if who != me and who.global_position.distance_to(ReefFittings.bell_at(p) + Vector3(-0.4, 0.3, 0)) < 0.6:
			_seat = 0.4
	me.angler.cancel()
	me.dive.put_away()
	me.velocity = Vector3.ZERO
	Sfx.play("plop", -8.0, 0.8)


func climb_out() -> void:
	var me := base.world.me
	var p: Base.Piece = base.pieces.get(ride)
	ride = 0
	if p == null or me == null:
		return
	var out := Basis(Vector3.UP, me.yaw) * Vector3.FORWARD
	var at := ReefFittings.bell_at(p) + Vector3(out.x, 0, out.z).normalized() * 1.35 + Vector3.UP * 0.15
	if at.y < base.world.ground_at(at + Vector3.UP):
		at.y = base.world.ground_at(at + Vector3.UP) + 0.1
	me.teleport(at)
	me.swimming = true
	Sfx.play("plop", -8.0, 1.0)


## Sitting in the bell: we go where it goes, and its air is ours.
func riding(me: Player, delta: float) -> bool:
	if _dirty:
		_look_round()
	if ways.moving(me, delta):
		me._breathe(delta)
		me._get_hungry(delta)
		return true
	ways.after(me, delta)
	if ride == 0:
		return false
	var p: Base.Piece = base.pieces.get(ride)
	if p == null or me.frozen:
		ride = 0
		return false
	me.velocity = Vector3.ZERO
	me.swimming = false
	me.climbing = false
	me.global_position = ReefFittings.bell_at(p) + Vector3(_seat, 0.16, 0)
	me._breathe(delta)
	me._get_hungry(delta)
	return true


## Air that isn't in any room: the bell we ride in.
func bell_air(me: Player) -> bool:
	return me.local and (ride != 0 or ways.chute != null or _seat_piece != 0 and me.sitting)


func sat_down(p: Base.Piece) -> void:
	_seat_piece = p.id


## Would this pod look different by now? Asked of the ones two cells from a change.
func changed(p: Base.Piece) -> bool:
	var now := ReefRooms.shape_of(base, p.cell).key()
	return p.parts.get("curve", "") != now


## Something you put down stands on this bit of sea floor.
func stands_on(at: Vector3, radius: float) -> bool:
	var c := Pieces.cell_of(at + Vector3.UP * 0.2)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for dl in range(-1, 2):
				for p: Base.Piece in _things.get(c + Vector3i(dx, dl, dz), []):
					if p.pos.distance_to(at) < radius + 0.6:
						return true
	return false


## A plain floor lies right over this bit of sea floor.
func boarded(at: Vector3, radius: float) -> bool:
	for x: float in [-radius, 0.0, radius]:
		for z: float in [-radius, 0.0, radius]:
			var c := Pieces.cell_of(at + Vector3(x, 0, z))
			for l in range(c.y - 1, c.y + 3):
				if base.slots.has(Vector4i(c.x, l, c.z, 0)) and not base.is_pod(Vector3i(c.x, l, c.z)):
					return true
	return false
