class_name SeaGround
extends RefCounted
## The room each piece takes up on the sea floor. What grows or lies there on its own is
## hidden while the piece stands and comes back when it's gone; nothing is taken away, and
## what people gather keeps its number.
##
## Rooms do the same through ReefClear, with the same lists: Scenery.sea_fields and
## Harvest.make_room. Only one of the two may do the hiding. When a keeper is set, it is
## told that something changed, reads boxes() and does it all.

const SQUARE := 6.0
const AROUND := 0.12              # a little air round every piece
const LEAVES := 0.6                # how far kelp you can pick reaches past its stalk

var base: Base
var keeper := Callable()          # ReefClear.touch, once the rooms look after this too
var _boxes := {}                  # piece id -> AABB
var _squares := {}                # square -> [field, number]
var _hidden := {}                 # "field,number" and gathered numbers hidden just now
var _picked := {}
var _stale := false


func clear() -> void:
	_boxes.clear()
	_touch()


func added(p: Base.Piece) -> void:
	if Pieces.LIST[p.kind].slot != "free" or p.pos.y > -0.6 or base.is_room(Pieces.cell_of(p.pos + Vector3.UP * 0.2)):
		return
	var size := Base.size_of(p.kind, p.data)
	var turn := Basis(Vector3.UP, p.yaw)
	var box := AABB(p.pos, Vector3.ZERO)
	for x: float in [-0.5, 0.5]:
		for z: float in [-0.5, 0.5]:
			box = box.expand(p.pos + turn * Vector3(size.x * x, 0, size.z * z))
	box = box.expand(p.pos + Vector3.UP * size.y).expand(p.pos - Vector3.UP * 0.6)
	_boxes[p.id] = box.grow(AROUND)
	_touch()


func removed(p: Base.Piece) -> void:
	if _boxes.erase(p.id):
		_touch()


## Every piece's room, for whoever keeps the sea out of things.
func boxes() -> Array:
	return _boxes.values()


## Would something this wide and tall at a spot stick into a piece?
func hides(at: Vector3, reach: float, tall: float) -> bool:
	for box: AABB in _boxes.values():
		if box.grow(reach).intersects(AABB(at, Vector3(0.01, tall, 0.01))):
			return true
	return false


func _touch() -> void:
	if keeper.is_valid():
		keeper.call()
	elif not _stale and not Net.dedicated:
		_stale = true
		refresh.call_deferred()


static func _square(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / SQUARE), floori(p.z / SQUARE))


## Once after a change, however many pieces came or went.
func refresh() -> void:
	_stale = false
	if keeper.is_valid() or not is_instance_valid(base) or base.world == null:
		return
	var fields: Array = base.world.scenery.sea_fields
	if _squares.is_empty():
		for f in fields.size():
			for i: int in fields[f][1].size():
				_squares.get_or_add(_square(fields[f][1][i].origin), []).append(Vector2i(f, i))
	var now := {}
	var picked := {}
	var h := base.world.harvest
	for box: AABB in _boxes.values():
		var from := _square(box.position - Vector3.ONE * 3.0)
		var to := _square(box.end + Vector3.ONE * 3.0)
		for x in range(from.x, to.x + 1):
			for z in range(from.y, to.y + 1):
				for item: Vector2i in _squares.get(Vector2i(x, z), []):
					var field: Array = fields[item.x]
					var t: Transform3D = field[1][item.y]
					var size := t.basis.y.length()
					if box.grow(field[2] * size).intersects(AABB(t.origin, Vector3(0.01, field[3] * size, 0.01))):
						now[item] = true
		for x in range(floori((box.position.x - 1.0) / 8.0), floori((box.end.x + 1.0) / 8.0) + 1):
			for z in range(floori((box.position.z - 1.0) / 8.0), floori((box.end.z + 1.0) / 8.0) + 1):
				for i: int in h._near.get(Vector2i(x, z), []):
					if box.grow(LEAVES if h.kinds[i] == "kelp" else 0.2).has_point(h.spots[i] + Vector3.UP * 0.1):
						picked[i] = true
	for item: Vector2i in _hidden:
		if not now.has(item):
			fields[item.x][0].set_instance_transform(item.y, fields[item.x][1][item.y])
	for item: Vector2i in now:
		if not _hidden.has(item):
			var t: Transform3D = fields[item.x][1][item.y]
			fields[item.x][0].set_instance_transform(item.y, Transform3D(t.basis * Basis.from_scale(Vector3.ONE * 0.0001), t.origin))
	for i: int in _picked:
		if not picked.has(i):
			h.make_room(i, 1.0)
	for i: int in picked:
		h.make_room(i, 0.0)
	_hidden = now
	_picked = picked


## What still sticks into a piece: should be empty. For the tests.
func trespassers() -> Array:
	var out: Array = []
	var fields: Array = base.world.scenery.sea_fields
	for f in fields.size():
		for i: int in fields[f][1].size():
			var t: Transform3D = fields[f][1][i]
			if not _hidden.has(Vector2i(f, i)) and hides(t.origin, 0.0, fields[f][3] * t.basis.y.length()):
				out.append(t.origin)
	return out
