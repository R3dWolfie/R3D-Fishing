class_name CabinMoves
extends RefCounted
## What moves by itself in the room of a ship. Furniture aboard is one mesh; the parts of it that
## swing, tick, turn or flicker are a second one, and shaders/aboard.gdshader moves them. Bulbs that
## twinkle and steam have a mesh each. So a whole ship is three draws more, however full it is,
## and no script runs for it. Only what sits in a swinging chair is worked out here, the same way.

enum Mode { STILL, FIRE, SWING, ROPE, HOUR, MINUTE, PENDULUM, BIRD, DISC, RUNNER, HANG, CLOTH, STEM, FOLD, LANTERN, FISH_HOUR }

const DECK_MODES := {DeckModels.Moves.CLOTH: Mode.CLOTH, DeckModels.Moves.HANG: Mode.HANG, DeckModels.Moves.STEM: Mode.STEM, DeckModels.Moves.FOLD: Mode.FOLD, DeckModels.Moves.GLOW: Mode.LANTERN}
const SWAYS := {CosyCorner.CHAIR: [Mode.ROPE, CosyLooks.SWING], "hammock": [Mode.ROPE, Homely.HAMMOCK_PIVOT], "porch_swing": [Mode.SWING, Homely.SWING_PIVOT]}
const UNDER_ROOF := 0.12           # how much of the wind gets into a cabin
const CLOCK_AT := Vector3(0, 0.40, 0.045)

static var _skin: ShaderMaterial
static var _mist: ShaderMaterial
static var _split := {}            # mesh -> [what stands still, [mode, corners] of what moves]


## Many moving parts in one mesh, each corner with its hinge.
class Parts:
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var hinge := PackedFloat32Array()
	var own := PackedFloat32Array()
	var edge := PackedFloat32Array()

	## `at` is where the piece stands, `hinge_at` and `part` are in its own space.
	func add(mesh: Mesh, at: Transform3D, mode: int, hinge_at: Vector3, id: int, air: float, part := Transform3D.IDENTITY) -> void:
		var a := CabinMoves.corners(mesh)
		if a.is_empty():
			return
		var to := at * part
		var h := at * hinge_at
		var yaw := atan2(-at.basis.x.z, at.basis.x.x)
		var lean := asin(clampf(-at.basis.z.y, -1.0, 1.0))
		verts.append_array(to * (a[0] as PackedVector3Array))
		norms.append_array(Transform3D(to.basis.orthonormalized(), Vector3.ZERO) * (a[1] as PackedVector3Array))
		cols.append_array(a[2])
		var raw: PackedFloat32Array = a[3] if mode in [Mode.CLOTH, Mode.FOLD] else PackedFloat32Array()
		var many := (a[0] as PackedVector3Array).size()
		hinge.append_array(CabinMoves.same([h.x, h.y, h.z, mode], many))
		own.append_array(CabinMoves.same([yaw, float(id % 97), air, lean], many))
		if raw.is_empty():
			edge.append_array(CabinMoves.same([0.0, 0.0, 0.0, 0.0], many))
			return
		for i in many:
			var way := at.basis * Vector3(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2])
			edge.append_array([way.x, way.y, way.z, raw[i * 4 + 3]])

	func commit() -> ArrayMesh:
		if verts.is_empty():
			return null
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_COLOR] = cols
		arrays[Mesh.ARRAY_CUSTOM0] = hinge
		arrays[Mesh.ARRAY_CUSTOM1] = own
		arrays[Mesh.ARRAY_CUSTOM2] = edge
		var kind := Mesh.ARRAY_CUSTOM_RGBA_FLOAT
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, kind << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | kind << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | kind << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT)
		return mesh


## The same four numbers for that many corners.
static func same(four: PackedFloat32Array, many: int) -> PackedFloat32Array:
	var out := four.duplicate()
	while out.size() < many * 4:
		out.append_array(out)
	out.resize(many * 4)
	return out


static func skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/aboard.gdshader")
	return _skin


static func mist() -> ShaderMaterial:
	if _mist == null:
		_mist = ShaderMaterial.new()
		_mist.shader = preload("res://shaders/aboard_steam.gdshader")
	return _mist


# ------------------------------------------------------------------ meshes as plain corners

static var _corners := {}


## A mesh as [places, normals, colours, its own four numbers], three corners to every triangle.
## Kept, because the same few models are asked for whenever anything on a ship changes.
static func corners(mesh: Mesh) -> Array:
	if mesh == null:
		return []
	var known: Array = _corners.get(mesh, [])
	if not known.is_empty():
		return known
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var raw := PackedFloat32Array()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		var r: PackedFloat32Array = a[Mesh.ARRAY_CUSTOM0] if a[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array else PackedFloat32Array()
		if n.size() != v.size():
			n.resize(v.size())
			n.fill(Vector3.UP)
		if c.size() != v.size():
			c.resize(v.size())
			c.fill(Color.WHITE)
		if a[Mesh.ARRAY_INDEX] != null:
			for i: int in a[Mesh.ARRAY_INDEX]:
				verts.append(v[i])
				norms.append(n[i])
				cols.append(c[i])
				if not r.is_empty():
					raw.append_array(r.slice(i * 4, i * 4 + 4))
		else:
			verts.append_array(v)
			norms.append_array(n)
			cols.append_array(c)
			raw.append_array(r)
	if _corners.size() > 600:
		_corners.clear()                   # presents and the like each have a mesh of their own
	known = [verts, norms, cols, raw]
	_corners[mesh] = known
	return known


## A mesh made for DeckBatches in two: what stands still, and a mesh for every way a part moves.
static func split(mesh: Mesh) -> Array:
	if _split.has(mesh):
		return _split[mesh]
	var a := corners(mesh)
	var raw: PackedFloat32Array = a[3]
	var heaps := {}
	for i in range(0, (a[0] as PackedVector3Array).size(), 3):
		var code := absf(raw[i * 4 + 3]) if not raw.is_empty() else 0.0
		var mode: int = DECK_MODES.get(int(code), Mode.STILL) if code >= 1.0 else Mode.STILL
		# Every hanging thing has a hinge of its own.
		var key: Variant = [mode, Vector3(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2]).snappedf(0.001)] if mode in [Mode.HANG, Mode.STEM, Mode.LANTERN] else [mode, Vector3.ZERO]
		var heap: Array = heaps.get_or_add(key, [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedFloat32Array()])
		heap[0].append_array((a[0] as PackedVector3Array).slice(i, i + 3))
		heap[1].append_array((a[1] as PackedVector3Array).slice(i, i + 3))
		heap[2].append_array((a[2] as PackedColorArray).slice(i, i + 3))
		if not raw.is_empty():
			heap[3].append_array(raw.slice(i * 4, i * 4 + 12))
	var still: ArrayMesh = null
	var moving: Array = []
	for key: Array in heaps:
		var part := _mesh_of(heaps[key])
		if key[0] == Mode.STILL:
			still = part
		else:
			moving.append([part, key[0], key[1]])
	_split[mesh] = [still, moving]
	return _split[mesh]


static func _mesh_of(heap: Array) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = heap[0]
	arrays[Mesh.ARRAY_NORMAL] = heap[1]
	arrays[Mesh.ARRAY_COLOR] = heap[2]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	_corners[mesh] = heap
	return mesh


# ------------------------------------------------------------------ what every piece is made of

## Puts the moving parts of a piece where they belong and returns the mesh of what stands still.
## null when nothing of it moves: then it's drawn whole, as before.
static func draw(room: Cabin.Room, at: Transform3D, air: float, moving: Parts, bulbs: Cabin.Merge, steam: Parts) -> Mesh:
	var id := room.id
	var on: bool = room.data.get("on", Cabin.LIGHTS[room.kind][4]) if Cabin.LIGHTS.has(room.kind) else true
	match room.kind:
		CosyCorner.CHAIR:
			moving.add(CosyCorner._soft("chair_basket", CosyLooks.chair_basket), at, Mode.ROPE, Vector3(0, CosyLooks.SWING, 0), id, air)
			return CosyCorner._soft("chair_stand", CosyLooks.chair_stand)
		"hammock", "porch_swing":
			var hammock := room.kind == "hammock"
			moving.add(Homely._cached("moving_" + room.kind, Homely._hammock if hammock else Homely._swing_bench), at, SWAYS[room.kind][0], Vector3(0, SWAYS[room.kind][1], 0), id, air)
			return Pieces.plain(room.kind)
		"tall_clock":
			moving.add(Homely._cached("hour", func(k: MeshKit) -> void: Homely._clock_hand(k, Vector3.ZERO, 0.146, 0.022)), at, Mode.HOUR, Homely.FACE + Vector3.BACK * 0.012, id, 0.0, Transform3D(Basis.IDENTITY, Homely.FACE + Vector3.BACK * 0.012))
			moving.add(Homely._cached("minute", func(k: MeshKit) -> void: Homely._clock_hand(k, Vector3.ZERO, 0.208, 0.015)), at, Mode.MINUTE, Homely.FACE + Vector3.BACK * 0.025, id, 0.0, Transform3D(Basis.IDENTITY, Homely.FACE + Vector3.BACK * 0.025))
			moving.add(Homely._cached("pendulum", Homely._pendulum), at, Mode.PENDULUM, Vector3(0, 1.235, 0), id, 0.0)
			return Pieces.plain(room.kind)
		CosyCorner.CLOCK:
			moving.add(CosyCorner._soft("fish_clock_hour", CosyLooks.clock_fish), at, Mode.FISH_HOUR, CLOCK_AT, id, 0.0, Transform3D(Basis.IDENTITY, CLOCK_AT))
			moving.add(CosyCorner._soft("fish_clock_minute", CosyLooks.clock_bubble), at, Mode.MINUTE, CLOCK_AT + Vector3(0, 0, 0.007), id, 0.0, Transform3D(Basis.IDENTITY, CLOCK_AT + Vector3(0, 0, 0.007)))
			return CosyCorner._soft("fish_clock_case", CosyLooks.clock)
		"wind_chime":
			moving.add(Homely._cached("chimes", Homely._chimes), at, Mode.HANG, Vector3(0, 1.87, 0), id, air)
			return Pieces.plain(room.kind)
		"sea_glass_chime":
			moving.add(FindLooks.chime_pendants(), at, Mode.HANG, Vector3(0, 1.04, 0), id, air)
			return Pieces.plain(room.kind)
		"sign":
			moving.add(Pieces.plain("sign_board"), at, Mode.HANG, Vector3(0, 1.48, 0), id, air)
			return Pieces.plain("sign_post")
		"lamp":
			moving.add(Pieces.plain("lamp_top"), at, Mode.HANG, Vector3(0, 1.64, 0), id, air)
			if on:
				moving.add(Pieces.plain("lamp_glow"), at, Mode.HANG, Vector3(0, 1.64, 0), id, air)
			return Pieces.plain("lamp_post")
		"parasol":
			moving.add(Homely._cached("canopy", Homely._canopy, true), at, Mode.CLOTH, Vector3.ZERO, id, air)
			return Pieces.plain(room.kind)
		"bunting":
			moving.add(Pieces.plain(room.kind), at, Mode.CLOTH, Vector3.ZERO, id, air)
			return ArrayMesh.new()
		"rose_trellis":
			moving.add(Homely._cached("roses", Homely._roses), at, Mode.STEM, Vector3(0, 0.89, 0), id, air)
			return Pieces.plain(room.kind)
		"bird_house":
			moving.add(Homely._cached("bird", Homely._bird), at, Mode.BIRD, Vector3(0, 1.511, 0.34), id, air, Transform3D(Basis.IDENTITY, Vector3(0, 1.511, 0.34)))
			return Pieces.plain(room.kind)
		"fireplace":
			if on:
				moving.add(_flame(), at, Mode.FIRE, Vector3(0, 0.288, 0.159), id, 0.0, Transform3D(Basis.IDENTITY, Vector3(0, 0.288, 0.159)))
			return Pieces.plain(room.kind)
		"dinner_table":
			moving.add(KitchenLooks._cached("dinner_table_runner", KitchenLooks._runner), at, Mode.RUNNER, Vector3.ZERO, id, 0.0)
			return KitchenLooks._cached("dinner_table_wood", KitchenLooks._table.bind(false))
		CosyCorner.TEA:
			moving.add(_flame(), at, Mode.FIRE, Vector3(-0.07, 0.655, -0.06), id, 0.0, Transform3D(Basis.from_scale(Vector3.ONE * 0.11), Vector3(-0.07, 0.655, -0.06)))
			if int(room.data.get("cups", 0)) > 0:
				_steam(steam, at, Vector3(0.15, 0.93, 0.03), 0.42)
			return null
		CosyCorner.RECORDS:
			var on_plate := Vector3(0.035, 0.231, 0.03)
			moving.add(CosyLooks.record(maxi(0, CosyCorner.playing(room.data) - 1)), at, Mode.DISC if CosyCorner.playing(room.data) > 0 else Mode.STILL, on_plate, id, 0.0, Transform3D(Basis.IDENTITY, on_plate))
			return null
		CosyCorner.WREATH:
			return CosyLooks.wreath(Seasons.of(Clock.day()))
		WinterTree.KIND:
			bulbs.add(GiftThings.part("tree_lights", WinterTree.lights), at)
			return null
	if DeckData.PIECES.has(room.kind):
		var halves := split(DeckModels.sample(room.kind))
		if (halves[1] as Array).is_empty():
			return null
		for part: Array in halves[1]:
			moving.add(part[0], at, part[1], part[2], id, air)
		return halves[0] if halves[0] != null else ArrayMesh.new()
	return null


static func _flame() -> ArrayMesh:
	return Homely._cached("flame", func(k: MeshKit) -> void: Homely._flames(k, Vector3.ZERO))


## The puffs of a kettle: each has its own middle, which goes along to the ship's space.
static func _steam(steam: Parts, at: Transform3D, where: Vector3, size: float) -> void:
	var a := corners(KitchenLooks._cached("steam", KitchenLooks._vapour.bind(false)))
	var to := at * Transform3D(Basis.from_scale(Vector3.ONE * size), where)
	steam.verts.append_array(to * (a[0] as PackedVector3Array))
	steam.norms.append_array(Transform3D(at.basis, Vector3.ZERO) * (a[1] as PackedVector3Array))
	steam.cols.append_array(a[2])
	var raw: PackedFloat32Array = a[3]
	for i in (a[0] as PackedVector3Array).size():
		var middle := to * Vector3(raw[i * 4], raw[i * 4 + 1], raw[i * 4 + 2])
		steam.hinge.append_array([middle.x, middle.y, middle.z, raw[i * 4 + 3]])
		steam.own.append_array([size, 0.0, 0.0, 0.0])
		steam.edge.append_array([0.0, 0.0, 0.0, 0.0])


# ------------------------------------------------------------------ now and then

static func dusk(always := false) -> float:
	return maxf(1.0 - smoothstep(-0.10, 0.12, Clock.sun()), 0.6 if always else 0.0)


## A few times a second: the light of the fairy lights with the evening, the wreath with the year, and
## a note from a chime in the wind.
static func tick(yard: Shipyard) -> void:
	var ear := yard.get_viewport().get_camera_3d()
	for ship: Ship in yard.ships.values():
		if ship.cabin == null:
			continue
		for light: OmniLight3D in ship.cabin._lights:
			if light.has_meta("dusk"):
				light.light_energy = float(light.get_meta("dusk")) * dusk(ship.cabin.plan.round)
				light.visible = light.light_energy > 0.02
		if ship.cabin.season != Seasons.of(Clock.day()):
			ship.cabin.season = Seasons.of(Clock.day())
			if ship.cabin.rooms.values().any(func(room: Cabin.Room) -> bool: return room.kind == CosyCorner.WREATH):
				ship.cabin.refresh()
		if ear != null and not Net.dedicated and not ship.cabin.plan.round and absf(Clock.now - Homely._nature_played) > 8.0 and ear.global_position.distance_squared_to(ship.global_position) < 100.0:
			_chime(ship)


static func _chime(ship: Ship) -> void:
	for room: Cabin.Room in ship.cabin.rooms.values():
		if room.kind in ["wind_chime", "sea_glass_chime"] and fposmod(Clock.now + room.id * 7.37, 56.0) < 0.52 and ship.cabin._air(room) > UNDER_ROOF and ship.yard.world.wind_at(ship.global_position + Vector3.UP * 2.0).length() > 0.65:
			Homely.note(room.kind, room.id, ship.cabin._root, room.pos + Vector3.UP * 1.43)
			return


# ------------------------------------------------------------------ whoever sits in one of them

## How far a seat that swings has moved just now, in the ship's space, for whoever sits in it. The
## same sums as in shaders/aboard.gdshader.
static func sway(ship: Ship, at: Vector3) -> Vector3:
	var room := GiftsAboard.seat_at(ship, at) if ship.cabin != null else null
	if room == null or not SWAYS.has(room.kind):
		return Vector3.ZERO
	var rope: bool = SWAYS[room.kind][0] == Mode.ROPE
	var turn := Basis(Vector3.UP, room.yaw)
	var up := (ship._body.global_basis.orthonormalized().inverse() * Vector3.UP).normalized()
	var air := ship.cabin._air(room)
	var blow := Wind.sample(ship._body.global_transform * room.pos, Wind.weather(Clock.now, Clock.DAY)).length() * air if air > 0.0 else 0.0
	var angle := sin(Clock.now * (1.66 if rope else 1.91) + (room.id % 97) * 0.71) * ((0.037 if rope else 0.084) + minf(1.5, blow) * 0.049)
	var lean := Vector2(-up.dot(turn.x) * 1.2 if rope else 0.0, -up.dot(turn.z) * 1.2 - angle)
	if lean.length() < 0.0001:
		return Vector3.ZERO
	var arm := turn.inverse() * (at - room.pos) - Vector3(0, SWAYS[room.kind][1], 0)
	return turn * (arm.rotated(Vector3(-lean.y, 0, lean.x).normalized(), lean.length()) - arm)
