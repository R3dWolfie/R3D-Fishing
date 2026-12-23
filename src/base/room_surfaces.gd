class_name RoomSurfaces
extends Node3D
## Batches are rebuilt only when a finish or its neighbours change.

const CHUNK := 8
static var _meshes := {}
static var _material: ShaderMaterial

class Batch:
	var drawing: MultiMeshInstance3D
	var index := {}
	var ids: Array[Vector2i] = []
	var transforms: Array[Transform3D] = []
	var values: Array[Color] = []

	func put(id: Vector2i, at: Transform3D, value: Color) -> void:
		var n: int = index.get(id, ids.size())
		if n == ids.size():
			ids.append(id)
			index[id] = n
			transforms.append(at)
			values.append(value)
		else:
			transforms[n] = at
			values[n] = value
		var mm := drawing.multimesh
		if ids.size() > mm.instance_count:
			mm.instance_count = maxi(4, mm.instance_count * 2)
			for i in ids.size():
				mm.set_instance_transform(i, transforms[i])
				mm.set_instance_custom_data(i, values[i])
		else:
			mm.set_instance_transform(n, at)
			mm.set_instance_custom_data(n, value)
		mm.visible_instance_count = ids.size()

	func erase(id: Vector2i) -> void:
		var n: int = index[id]
		var last := ids.size() - 1
		var mm := drawing.multimesh
		if n != last:
			var other := ids[last]
			ids[n] = other
			index[other] = n
			transforms[n] = transforms[last]
			values[n] = values[last]
			mm.set_instance_transform(n, transforms[n])
			mm.set_instance_custom_data(n, values[n])
		ids.pop_back()
		transforms.pop_back()
		values.pop_back()
		index.erase(id)
		mm.visible_instance_count = ids.size()


var _batches := {}
var _places := {}


static func material() -> ShaderMaterial:
	if _material == null:
		_material = ShaderMaterial.new()
		_material.shader = preload("res://shaders/room_paper.gdshader")
	return _material


func _batch(group: String, model: ArrayMesh) -> Batch:
	var batch: Batch = _batches.get(group)
	if batch != null:
		return batch
	batch = Batch.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = model
	batch.drawing = MultiMeshInstance3D.new()
	batch.drawing.multimesh = mm
	batch.drawing.material_override = material()
	batch.drawing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(batch.drawing, 260.0)
	add_child(batch.drawing)
	_batches[group] = batch
	return batch


func clear() -> void:
	for batch: Batch in _batches.values():
		batch.drawing.hide()
		batch.drawing.queue_free()
	_batches.clear()
	_places.clear()


func forget(id: int) -> void:
	for side in 2:
		_erase(Vector2i(id, side))


func _erase(face: Vector2i) -> void:
	var group: String = _places.get(face, "")
	if group.is_empty():
		return
	var batch: Batch = _batches[group]
	batch.erase(face)
	_places.erase(face)
	if batch.ids.is_empty():
		batch.drawing.queue_free()
		_batches.erase(group)


func dress(base: Base, p: Base.Piece) -> void:
	if Net.dedicated or not (p.kind in RoomFinishes.WALLS or p.kind in RoomFinishes.DECKS or p.kind in RoomFinishes.ROOFS):
		return
	for side in 2:
		var face := Vector2i(p.id, side)
		var saved := RoomFinishes.on_face(p, side)
		if not RoomFinishes.valid(saved.x, RoomFinishes.floor_face(p, side)) or not RoomFinishes.supported(p, side):
			_erase(face)
			continue
		var variant: int = p.parts.get("paper_shape", 0)
		var group := "%s:%d:%d:%d:%d:%d" % [p.kind, side, variant, floori(float(p.cell.x) / CHUNK), p.cell.y, floori(float(p.cell.z) / CHUNK)]
		if _places.get(face) != group:
			_erase(face)
			_places[face] = group
		var params := RoomFinishes.shader_data(saved.x, saved.y, edges(base, p, side, saved.x))
		_batch(group, mesh(p.kind, side, variant)).put(face, pose(p), Color(params.x, params.y, params.z, params.w))


## Only the cells bordering a change can gain or lose edging.
func around(base: Base, p: Base.Piece) -> void:
	if RoomFinishes.floor_face(p, 0):
		for x in range(-1, 2):
			for z in range(-1, 2):
				var n := _floor_piece(base, p.cell + Vector3i(x, 0, z))
				if n != null and n != p and RoomFinishes.pattern(RoomFinishes.on_face(n, 0).x) == RoomFinishes.CARPET:
					dress(base, n)
	if Pieces.LIST[p.kind].slot in ["edge", "plane", "volume"]:
		for origin: Vector3i in [p.cell, p.cell + Pieces.DIRS[posmod(p.dir, 4)]]:
			for x in range(-1, 2):
				for z in range(-1, 2):
					var c := origin + Vector3i(x, 0, z)
					for slot in [2, 3]:
						var wall := base.piece_in(Base.key(c, slot))
						if wall != null and (wall.data.has("paper0") or wall.data.has("paper1")):
							dress(base, wall)


static func pose(p: Base.Piece) -> Transform3D:
	var at := p.node.transform.orthonormalized()
	if p.kind in ["ramp", "stairs"]:
		at.basis *= Pieces.dir_basis(p.dir)
	return at


static func edges(base: Base, p: Base.Piece, side: int, finish: int) -> int:
	if p.kind in RoomFinishes.WALLS:
		var wall := Base.slot_key(p.kind, p.cell, p.dir)
		var c := Vector3i(wall.x, wall.y, wall.z)
		var axis := Vector3i.RIGHT if wall.w == 2 else Vector3i(0, 0, 1)
		var cross := Vector3i(0, 0, 1) if wall.w == 2 else Vector3i.RIGHT
		var room := c + axis * side
		var result := 16 if base.slots.has(Base.key(room, 0)) or base.is_room(room) else 0
		if result > 0 and p.kind not in ["half_wall", "glass_wall"]:
			var left := room + (Vector3i.ZERO if wall.w == 2 else -cross)
			var right := room + (-cross if wall.w == 2 else Vector3i.ZERO)
			var kind_left := base.kind_in(Base.key(left, 3 if wall.w == 2 else 2))
			var kind_right := base.kind_in(Base.key(right, 3 if wall.w == 2 else 2))
			result |= 32 if kind_left in RoomFinishes.WALLS else 0
			result |= 64 if kind_right in RoomFinishes.WALLS else 0
		return result
	if side != 0 or RoomFinishes.pattern(finish) != RoomFinishes.CARPET:
		return 0
	var mask := 0
	for i in 4:
		if not _same_floor(base, p.cell + Pieces.DIRS[i], finish):
			mask |= 1 << i
	for i in 4:
		var next := (i + 1) % 4
		if mask & ((1 << i) | (1 << next)) == 0:
			var corner := p.cell + Pieces.DIRS[i] + Pieces.DIRS[next]
			if not _same_floor(base, corner, finish):
				mask |= 16 << i
	return mask


static func _floor_piece(base: Base, cell: Vector3i) -> Base.Piece:
	var p := base.piece_in(Base.key(cell, 0))
	if p == null and base.is_room(cell):
		p = base.piece_in(Base.key(cell, 1))
	return p


static func _same_floor(base: Base, cell: Vector3i, finish: int) -> bool:
	var p := _floor_piece(base, cell)
	return p != null and RoomFinishes.on_face(p, 0).x == finish


static func mesh(kind: String, side: int, variant := 0) -> ArrayMesh:
	var id := "%s:%d:%d" % [kind, side, variant]
	if not _meshes.has(id):
		var k := MeshKit.new()
		if kind in RoomFinishes.WALLS:
			_wall(k, kind, side)
		else:
			_deck(k, kind, side, variant)
		_meshes[id] = k.commit()
	return _meshes[id]


static func _wall_rect(k: MeshKit, x: Vector2, y: Vector2, z: float, mark := 0.0) -> void:
	k.quad_out(Vector3(x.x, y.x, z), Vector3(x.y, y.x, z), Vector3(x.y, y.y, z), Vector3(x.x, y.y, z),
		Color(1, mark, 0), Vector3.ZERO)


static func _moulding(k: MeshKit, span: Vector2, height: Vector2, z: float, mark: float) -> void:
	var inside := Vector3(0, height.x - 0.16, 0)
	var sign_z := signf(z)
	var edge := z - sign_z * 0.036
	var color := Color(1, mark, 0)
	var shelf := [Vector2(height.x, edge), Vector2(height.x + 0.025, z),
		Vector2(height.y - 0.032, z), Vector2(height.y, edge)]
	for i in 3:
		var a: Vector2 = shelf[i]
		var b: Vector2 = shelf[i + 1]
		k.quad_out(Vector3(span.x, a.x, a.y), Vector3(span.y, a.x, a.y),
			Vector3(span.y, b.x, b.y), Vector3(span.x, b.x, b.y), color, inside)
	for x: float in [span.x, span.y]:
		var guide := Vector3(lerpf(x, (span.x + span.y) * 0.5, 0.01), height.x, 0)
		k.quad_out(Vector3(x, shelf[0].x, shelf[0].y), Vector3(x, shelf[1].x, shelf[1].y),
			Vector3(x, shelf[2].x, shelf[2].y), Vector3(x, shelf[3].x, shelf[3].y), color, guide)


static func _wall(k: MeshKit, kind: String, side: int) -> void:
	var sign_z := -1.0 if side == 0 else 1.0
	var z := sign_z * 0.064
	match kind:
		"window":
			_wall_rect(k, Vector2(-1.4, 1.4), Vector2(0, 0.895), z)
			_wall_rect(k, Vector2(-1.4, 1.4), Vector2(2.10, 2.5), z)
			for s: float in [-1.0, 1.0]:
				_wall_rect(k, Vector2(0.8, 1.4) * s, Vector2(0.895, 2.10), z)
		"door":
			for s: float in [-1.0, 1.0]:
				_wall_rect(k, Vector2(0.70, 1.4) * s, Vector2(0, 2.2), z)
			_wall_rect(k, Vector2(-1.4, 1.4), Vector2(2.2, 2.5), z)
		"round_window":
			z = sign_z * 0.077
			var levels: Array[float] = [-1.36, -0.88, -0.81, -0.72, -0.58, -0.43, -0.24, 0.0, 0.24, 0.43, 0.58, 0.72, 0.81, 0.88, 1.14]
			for i in levels.size() - 1:
				var low := levels[i]
				var high := levels[i + 1]
				var a := sqrt(maxf(0, 0.88 ** 2 - low ** 2))
				var b := sqrt(maxf(0, 0.88 ** 2 - high ** 2))
				for s: float in [-1.0, 1.0]:
					k.quad_out(Vector3(s * a, 1.36 + low, z), Vector3(s * 1.39, 1.36 + low, z),
						Vector3(s * 1.39, 1.36 + high, z), Vector3(s * b, 1.36 + high, z), Color.RED, Vector3.ZERO)
		"glass_wall":
			z = sign_z * 0.026
			for s: float in [-1.0, 1.0]:
				_wall_rect(k, Vector2(0.053, 1.39) * s, Vector2(0.15, 1.941), z)
				_wall_rect(k, Vector2(0.053, 1.39) * s, Vector2(1.999, 2.353), z)
		"half_wall":
			_wall_rect(k, Vector2(-1.46, 1.46), Vector2(0.183, 0.899), sign_z * 0.163)
		_:
			_wall_rect(k, Vector2(-1.4, 1.4), Vector2(0, 2.5), z)
	if kind not in ["glass_wall", "half_wall"]:
		var spans := [Vector2(-1.5, -0.71), Vector2(0.71, 1.5)] if kind == "door" else [Vector2(-1.5, 1.5)]
		for span: Vector2 in spans:
			_moulding(k, span, Vector2(0.015, 0.14), sign_z * 0.135, 1.0 / 7.0)
		_wall_rect(k, Vector2(-1.5, -1.37), Vector2(0.14, 2.49), sign_z * 0.114, 2.0 / 7.0)
		_wall_rect(k, Vector2(1.37, 1.5), Vector2(0.14, 2.49), sign_z * 0.114, 4.0 / 7.0)


static func _flat(k: MeshKit, x: Vector2, z: Vector2, y: float, top: bool) -> void:
	k.quad_out(Vector3(x.x, y, z.x), Vector3(x.y, y, z.x), Vector3(x.y, y, z.y), Vector3(x.x, y, z.y),
		Color.BLACK, Vector3(0, y + (-1.0 if top else 1.0), 0))


static func _deck(k: MeshKit, kind: String, side: int, variant: int) -> void:
	var top := side == 0
	var full := Vector2(-1.5, 1.5)
	match kind:
		"roof", "skylight":
			var ring := Pieces.roof_ring(variant)
			var offset := Vector3.DOWN * (0.105 if kind == "roof" else 0.027)
			for i in 8:
				k.tri_out(Vector3.UP * Pieces.ROOF_RISE + offset, ring[i] + offset, ring[(i + 1) % 8] + offset, Color.BLACK, Vector3.UP * 5.0)
		"ramp", "stairs":
			var b := 0.0 if variant == 0 else -0.5
			var dy := 0.005 if top else (-0.126 if kind == "ramp" else -0.21)
			if kind == "stairs" and top:
				for i in range(roundi(b * 10.0), 10):
					var t := (i + 0.5) / 10.0
					var z := Pieces.STAIR_RUN * (1.0 - t) - 1.5
					_flat(k, Vector2(-1.15, 1.15), Vector2(z - 0.14, z + 0.14), t * Pieces.LEVEL + 0.054, true)
			else:
				var x := 1.10 if kind == "ramp" else 1.15
				var a := Vector3(0, b * Pieces.LEVEL + dy, Pieces.STAIR_RUN * (1.0 - b) - 1.5)
				var end := Vector3(0, Pieces.LEVEL + dy, -1.5)
				k.quad_out(a - Vector3.RIGHT * x, a + Vector3.RIGHT * x, end + Vector3.RIGHT * x, end - Vector3.RIGHT * x,
					Color.BLACK, Vector3(0, -2 if top else 5, 0))
		"hatch":
			var h := Pieces.HOLE + (0.10 if top else 0.0)
			var y := 0.006 if top else -0.165
			for s: float in [-1.0, 1.0]:
				_flat(k, full, Vector2(h, 1.5) * s, y, top)
				_flat(k, Vector2(h, 1.5) * s, Vector2(-h, h), y, top)
		"glass_floor":
			for z: Vector2 in [Vector2(-1.273, -0.039), Vector2(0.039, 1.273)]:
				for x: Vector2 in [Vector2(-1.273, -0.689), Vector2(-0.611, 0.611), Vector2(0.689, 1.273)]:
					_flat(k, x, z, -0.019 if top else -0.088, top)
		"big_dome":
			ReefLooks.deck_dome(k, variant, ReefLooks.FLOOR + 0.011)
		"pod", "dug":
			var y := (ReefLooks.FLOOR + 0.011 if kind == "pod" else 0.046) if top else (2.397 if kind == "pod" else 2.35)
			if kind == "pod":
				ReefLooks.deck(k, variant, y, top)
				return
			_flat(k, full, full, y, top)
		_:
			_flat(k, full, full, 0.006 if top else -0.126, top)
