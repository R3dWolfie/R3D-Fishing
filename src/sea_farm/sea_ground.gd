class_name SeaGround
extends RefCounted
## The room each piece takes up on the sea floor. ReefClear reads the boxes and hides what
## grows or lies there while the piece stands. Nothing is taken away, and what people gather
## keeps its number.

const AROUND := 0.12              # a little air round every piece

var base: Base
var _boxes := {}                  # piece id -> AABB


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
	base.reef.sea.touch()


## What makes room just now, and what still sticks into a piece, for the tests.
func hidden() -> int:
	var n := 0
	for f: ReefClear.Field in base.reef.sea.fields:
		for share in f.share:
			n += int(share < 1.0)
	return n


func trespassers() -> Array:
	var out: Array = []
	for f: ReefClear.Field in base.reef.sea.fields:
		for i in f.home.size():
			if f.share[i] > 0.0 and hides(f.home[i].origin, 0.0, f.tall * f.share[i] * f.home[i].basis.y.length()):
				out.append(f.home[i].origin)
	return out
