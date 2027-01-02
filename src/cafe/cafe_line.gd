class_name CafeLine
extends Node3D
## The dotted line on the floor round a restaurant, and a ring on the table wherever a guest may
## sit. It's there while you look at the sign, hold one, or build a table or a seat nearby.

const DOT := Vector3(0.34, 0.025, 0.075)
const LOOK := 0.12                       # seconds between two looks round
const STAYS := 1.2                       # and how long it stays after the last reason for it
const CHALK := Color("ffe7b3")

var cafe: Cafe
var _dots := MultiMeshInstance3D.new()
var _rings := MultiMeshInstance3D.new()
var _paint := StandardMaterial3D.new()
var _next := 0.0
var _left := 0.0
var _drawn: Array = []


func _ready() -> void:
	_paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_paint.albedo_color = CHALK
	_paint.disable_fog = true
	var box := BoxMesh.new()
	box.size = DOT
	var ring := TorusMesh.new()
	ring.inner_radius = 0.105
	ring.outer_radius = 0.155
	ring.rings = 18
	ring.ring_segments = 6
	for pair: Array in [[_dots, box], [_rings, ring]]:
		var node: MultiMeshInstance3D = pair[0]
		node.multimesh = MultiMesh.new()
		node.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		node.multimesh.mesh = pair[1]
		node.material_override = _paint
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	hide()


func _process(delta: float) -> void:
	if Net.dedicated or not Net.active or cafe.world.me == null:
		hide()
		return
	_next -= delta
	if _next <= 0.0:
		_next = LOOK
		var row := {} if Controls.clean else _wanted()
		if not row.is_empty():
			_left = STAYS
			_draw(row)
	_left -= delta
	visible = _left > 0.0
	if visible:
		_dots.transparency = 1.0 - clampf(_left / 0.4, 0.0, 1.0)
		_rings.transparency = _dots.transparency


## Which line to show: {area, places, key}, or nothing.
func _wanted() -> Dictionary:
	var me := cafe.world.me
	var aimed := me.hands.aimed_piece() if not me.building() else null
	if aimed != null and aimed.kind == CafeData.SIGN and aimed.id > 0:
		return _of(aimed)
	if not me.building():
		return {}
	var builder := me.hands.builder
	if builder.kind.is_empty() or Pieces.LIST[builder.kind].slot != "free":
		return {}
	var at: Vector3 = builder._pos
	if builder.kind == CafeData.SIGN:
		var rooms := cafe.world.neighbours.rooms
		return {"area": CafeSite.area_of(cafe.world.base, rooms, at), "places": [], "key": [at.snapped(Vector3.ONE * 0.05), cafe.world.neighbours._layout]}
	var info: Dictionary = Pieces.LIST[builder.kind]
	if not info.has("seat") and not info.get("table", false) and not builder.kind.contains("table") and builder.kind != ElectricData.BAR:
		return {}
	var best: Base.Piece = null
	for s: Base.Piece in cafe.signs():
		if s.pos.distance_to(at) < CafeData.REACH and (best == null or s.pos.distance_to(at) < best.pos.distance_to(at)):
			best = s
	return _of(best) if best != null else {}


func _of(sign_: Base.Piece) -> Dictionary:
	var s := cafe.site(sign_.id)
	return {"area": cafe.area(sign_), "places": s.places + s.stools if s != null else [], "key": [sign_.id, cafe.area(sign_).hash(), cafe.world.neighbours._layout, sign_.pos]}


func _draw(row: Dictionary) -> void:
	if row.key == _drawn:
		return
	_drawn = row.key
	var spots := dots(cafe.world, row.area)
	_dots.multimesh.instance_count = spots.size()
	for i in spots.size():
		_dots.multimesh.set_instance_transform(i, spots[i])
	_rings.multimesh.instance_count = row.places.size()
	for i in row.places.size():
		_rings.multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY, row.places[i].plate + Vector3.UP * 0.02))


## The line itself, along every side of a square that has no other beside it.
static func dots(world: World, cells: Dictionary) -> Array[Transform3D]:
	var out: Array[Transform3D] = []
	for c: Vector3i in cells:
		for d in 4:
			if cells.has(c + Pieces.DIRS[d]):
				continue
			var dir := Vector3(Pieces.DIRS[d])
			var along := Vector3(dir.z, 0, dir.x)
			for k in 5:
				_dot(world, out, Pieces.center(c) + dir * 1.24 + along * (k - 2) * 0.6, Pieces.level_y(c.y), 0.0 if absf(along.x) > 0.5 else PI * 0.5)
	return out


## One dash on whatever floor there is, none over open water or on another floor.
static func _dot(world: World, out: Array[Transform3D], p: Vector3, y: float, yaw: float) -> void:
	var c := NeighbourRoom.cell_at(Vector3(p.x, y, p.z))
	var base := world.base
	var floor_y := Pieces.level_y(c.y)
	if not base.is_room(c) and not Pieces.role(base.kind_in(Base.key(c, 0))) in ["floor", "hatch"]:
		floor_y = world.ground_at(Vector3(p.x, y + 1.2, p.z))
		if base.is_wet(Vector3(p.x, floor_y + 0.1, p.z)):
			return
	if absf(floor_y - y) < CafeData.FLOOR:
		out.append(Transform3D(Basis(Vector3.UP, yaw), Vector3(p.x, floor_y + 0.03, p.z)))
