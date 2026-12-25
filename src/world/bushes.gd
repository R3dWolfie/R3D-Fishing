class_name Bushes
extends Node
## The round shrubs on the home island step aside for what is set down there, and so do the grass
## and the small flowers of both islands. Otherwise a stool stood in the middle of a shrub and a
## guest sat in it, and daisies grew through a bed of carrots. Take it away and they're back.

const SQUARE := 4.0
const WIDE := 0.55                 # half of a shrub of size 1
const PATCH := 2.0                 # the squares of the meadow, which has many more in it
const BLADE := 0.12
const OVERHEAD := ["bunting", "string_lights", "sun_sail", "hammock", "hanging_chair", "porch_swing", "bell_line"]      # grass goes on under these

var world: World
var _spots := {}                   # square -> [[drawing, number, where it belongs]]
var _meadow := {}
var _aside := []                   # the ones that are hidden now
var _layout := -1


func _ready() -> void:
	_sort(world.scenery.bushes, _spots, SQUARE)
	_sort(world.scenery.meadow, _meadow, PATCH)


static func _sort(rows: Array, into: Dictionary, side: float) -> void:
	for row: Array in rows:
		for i: int in row[1].size():
			var at: Transform3D = row[1][i]
			into.get_or_add(Vector2i(floori(at.origin.x / side), floori(at.origin.z / side)), []).append([row[0], i, at])


func _process(_delta: float) -> void:
	if _layout != world.neighbours._layout:
		_layout = world.neighbours._layout
		settle()


func settle() -> void:
	for bush: Array in _aside:
		bush[0].set_instance_transform(bush[1], bush[2])
	_aside.clear()
	for p: Base.Piece in world.base.pieces.values():
		if Pieces.role(p.kind) == "floor" and p.cell.y >= 0:
			_step_aside(_spots, SQUARE, WIDE, p, Vector3(3.0, 3.0, 3.0), p.at())
		if Pieces.LIST[p.kind].slot != "free":
			continue                    # the plants' shader keeps the grass out of floors
		var size := Base.size_of(p.kind, p.data)
		_step_aside(_spots, SQUARE, WIDE, p, size)
		if not p.kind in OVERHEAD:
			_step_aside(_meadow, PATCH, BLADE, p, size)


func _step_aside(spots: Dictionary, side: float, wide: float, p: Base.Piece, size: Vector3, pos := p.pos) -> void:
	var far := maxf(size.x, size.z) * 0.71 + wide * 1.3
	for x in range(floori((pos.x - far) / side), floori((pos.x + far) / side) + 1):
		for z in range(floori((pos.z - far) / side), floori((pos.z + far) / side) + 1):
			for one: Array in spots.get(Vector2i(x, z), []):
				var at: Transform3D = one[2]
				if hides(at, pos, p.yaw, size, wide):
					one[0].set_instance_transform(one[1], Transform3D(Basis.from_scale(Vector3.ONE * 0.001), at.origin))
					_aside.append(one)


static func hides(plant: Transform3D, pos: Vector3, yaw: float, size: Vector3, wide := WIDE) -> bool:
	var to := (plant.origin - pos).rotated(Vector3.UP, -yaw)
	var room := wide * plant.basis.x.length()
	return absf(to.x) < size.x * 0.5 + room and absf(to.z) < size.z * 0.5 + room and to.y < size.y and to.y > -1.2
