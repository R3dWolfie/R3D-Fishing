class_name Bushes
extends Node
## The round shrubs on the home island step aside for what is set down there. Otherwise a stool
## stood in the middle of one and a guest sat in it. Take the stool away and it's back.

const SQUARE := 4.0
const WIDE := 0.55                 # half of a shrub of size 1

var world: World
var _spots := {}                   # square -> [[drawing, number, where it belongs]]
var _aside := []                   # the ones that are hidden now
var _layout := -1


func _ready() -> void:
	for row: Array in world.scenery.bushes:
		for i: int in row[1].size():
			var at: Transform3D = row[1][i]
			_spots.get_or_add(Vector2i(floori(at.origin.x / SQUARE), floori(at.origin.z / SQUARE)), []).append([row[0], i, at])


func _process(_delta: float) -> void:
	if _layout != world.neighbours._layout:
		_layout = world.neighbours._layout
		settle()


func settle() -> void:
	for bush: Array in _aside:
		bush[0].set_instance_transform(bush[1], bush[2])
	_aside.clear()
	for p: Base.Piece in world.base.pieces.values():
		if Pieces.LIST[p.kind].slot != "free":
			continue                    # floors do it in the plants' shader
		var size := Base.size_of(p.kind, p.data)
		var square := Vector2i(floori(p.pos.x / SQUARE), floori(p.pos.z / SQUARE))
		var far := ceili((maxf(size.x, size.z) * 0.71 + WIDE) / SQUARE)
		for x in range(-far, far + 1):
			for z in range(-far, far + 1):
				for bush: Array in _spots.get(square + Vector2i(x, z), []):
					var at: Transform3D = bush[2]
					if hides(at, p.pos, p.yaw, size):
						bush[0].set_instance_transform(bush[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at.origin))
						_aside.append(bush)


static func hides(bush: Transform3D, pos: Vector3, yaw: float, size: Vector3) -> bool:
	var to := (bush.origin - pos).rotated(Vector3.UP, -yaw)
	var room := WIDE * bush.basis.x.length()
	return absf(to.x) < size.x * 0.5 + room and absf(to.z) < size.z * 0.5 + room and to.y < size.y and to.y > -1.2
