class_name WildClear
extends Node
## Wild kelp and loose rocks make room for what people build under water: none of them
## grows through a room, a piece of furniture or a snail's shell. They come back when the
## piece goes. The ones that are only there to look at go on every computer that draws any,
## like the reef's corals do in Reef._refresh_cover. The kelp and ore you can gather go on
## the host, the same way as when somebody had picked them.

const CELL := 8.0
const GONE := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3(0, -900, 0))

var world: World
var _things := {}                    # Vector2i of CELL -> [[multimesh, number, transform, radius, tall, hidden]]
var _grown := {}                     # the same squares -> numbers of things to gather
var _sizes := {}                     # their kind -> [radius, tall]
var _spots := PackedVector2Array()
var _asked := false


func _ready() -> void:
	world.base.child_entered_tree.connect(_changed)
	world.base.child_exiting_tree.connect(_changed)
	for i in world.harvest.spots.size():
		var at := world.harvest.spots[i]
		if at.y < -0.8:
			_grown.get_or_add(_cell(at.x, at.z), []).append(i)
	if DisplayServer.get_name() == "headless":
		return
	for node: Node in get_tree().get_nodes_in_group("wild"):
		var mm := (node as MultiMeshInstance3D).multimesh
		var size := mm.mesh.get_aabb().size
		for i in mm.instance_count:
			var at := mm.get_instance_transform(i)
			if at.origin.y > -0.8:
				continue
			var big := at.basis.x.length()
			var tall := size.y * big
			_things.get_or_add(_cell(at.origin.x, at.origin.z), []).append([mm, i, at, maxf(size.x, size.z) * 0.5 * big + 0.3, tall if size.y > 3.0 else tall * 0.6, false])


static func _cell(x: float, z: float) -> Vector2i:
	return Vector2i(floori(x / CELL), floori(z / CELL))


func _changed(node: Node) -> void:
	if not node is Node3D or (node as Node3D).position.y > 1.0:
		return
	_spots.append(Vector2(node.position.x, node.position.z))
	if not _asked:
		_asked = true
		_refresh.call_deferred()


func _refresh() -> void:
	_asked = false
	if not is_inside_tree():
		return
	var cells := {}
	for spot in _spots:
		for x in range(-1, 2):
			for z in range(-1, 2):
				cells[_cell(spot.x, spot.y) + Vector2i(x, z)] = true
	_spots.clear()
	# What stands on the sea floor, by the same squares, so nothing asks every piece.
	var stands := {}
	for p: Base.Piece in world.base.pieces.values():
		if Pieces.LIST[p.kind].slot == "free" and p.pos.y < 0.0:
			stands.get_or_add(_cell(p.pos.x, p.pos.z), []).append(p)
	for c: Vector2i in cells:
		if world.hosting:
			for i: int in _grown.get(c, []):
				if world.harvest.is_there(i) and _blocks(i, stands):
					world.harvest.away[i] = 60.0           # Harvest asks again before it grows back
					world.harvest._set_there.rpc(i, false)
		for thing: Array in _things.get(c, []):
			var hide := _in_the_way((thing[2] as Transform3D).origin, thing[3], thing[4], stands, thing[3])
			if hide != thing[5]:
				thing[5] = hide
				(thing[0] as MultiMesh).set_instance_transform(thing[1], GONE if hide else thing[2])


## Is something built where this grows? For Harvest, before it brings one back.
func over(i: int) -> bool:
	var at := world.harvest.spots[i]
	if at.y > -0.8:
		return false
	var stands := {}
	for p: Base.Piece in world.base.pieces.values():
		if Pieces.LIST[p.kind].slot == "free" and p.pos.distance_squared_to(at) < 36.0:
			stands.get_or_add(_cell(p.pos.x, p.pos.z), []).append(p)
	return _blocks(i, stands)


func _blocks(i: int, stands: Dictionary) -> bool:
	var kind := world.harvest.kinds[i]
	if not _sizes.has(kind):
		var box := Harvest._mesh(kind).get_aabb().size
		_sizes[kind] = [maxf(box.x, box.z) * 0.5, box.y]
	# A room pushes all of it aside, a chest or a snail only what it really stands in.
	return _in_the_way(world.harvest.spots[i], _sizes[kind][0], _sizes[kind][1], stands, minf(0.45, _sizes[kind][0]))


func _in_the_way(at: Vector3, wide: float, tall: float, stands: Dictionary, close: float) -> bool:
	var low := floori((at.y - Pieces.DATUM) / Pieces.LEVEL)
	var high := floori((at.y + tall - Pieces.DATUM) / Pieces.LEVEL)
	for x: float in [-1.0, 0.0, 1.0]:
		for z: float in [-1.0, 0.0, 1.0]:
			var cell := Pieces.cell_of(at + Vector3(x * wide, 0, z * wide))
			for level in range(low, mini(high, 0) + 1):
				if world.base.is_room(Vector3i(cell.x, level, cell.z)):
					return true
	var c := _cell(at.x, at.z)
	for x in range(-1, 2):
		for z in range(-1, 2):
			for p: Base.Piece in stands.get(c + Vector2i(x, z), []):
				var size := Base.size_of(p.kind, p.data)
				var room := close + maxf(size.x, size.z) * 0.5
				if p.pos.y < at.y + tall and p.pos.y + size.y > at.y - 0.5 and Vector2(p.pos.x - at.x, p.pos.z - at.z).length_squared() < room * room:
					return true
	return false
