class_name Picnic
## A blanket on the grass with a basket, for two. The cloth lies on the ground as the ground is, up
## and down. You sit down on it beside each other, and what you set on the two little mats you eat
## right there, without getting up.

const KIND := "picnic_blanket"
const SIDE := 0.62                 # from the middle to where each of them sits
const BACK := 0.46                 # and how far back
const SIZE := Vector3(2.60, 0.40, 2.25)
const MAT := -0.40                 # where the plates go
const BASKET := Vector3(0, 0, -0.74)
const THICK := 0.018               # the cloth over the ground
const PIECES := {KIND: {"name": "Picnic blanket", "tab": "Garden", "slot": "free", "cost": {"fibre": 8, "plank": 1}, "size": SIZE, "seat": 0.24, "top": 0.04, "flat": true, "dry": true,
	"about": "E to sit, with room for two. Set food on the mats and eat it there"}}


static func is_one(kind: String) -> bool:
	return kind == KIND


## How far the ground is above or below the middle of the blanket. On a floor it's level.
static func ground(p: Base.Piece, x: float, z: float) -> float:
	var world: World = Net._world
	if world == null or absf(world.terrain.height(p.pos.x, p.pos.z) - p.pos.y) > 0.25:
		return 0.0
	var at := p.pos + Vector3(x, 0, z).rotated(Vector3.UP, p.yaw)
	return clampf(world.terrain.height(at.x, at.z) - p.pos.y, -0.9, 0.9)


## The highest ground right around a spot, so no hump pokes through the cloth.
static func over(p: Base.Piece, x: float, z: float, reach := 0.045) -> float:
	var most := ground(p, x, z)
	for by: Vector2 in [Vector2(reach, 0), Vector2(-reach, 0), Vector2(0, reach), Vector2(0, -reach)]:
		most = maxf(most, ground(p, x + by.x, z + by.y))
	return most


static func spots(p: Base.Piece) -> Array[Vector3]:
	return [Vector3(-SIDE, over(p, -SIDE, MAT, 0.2) + 0.04, MAT), Vector3(SIDE, over(p, SIDE, MAT, 0.2) + 0.04, MAT)]


## Where somebody sits, from the middle, `x` to the side: bottom on the cloth.
static func seat(p: Base.Piece, x: float) -> Vector3:
	return Vector3(x, over(p, x, BACK, 0.12) + THICK - 0.125, BACK).rotated(Vector3.UP, p.yaw)


static func furnish(base: Base, p: Base.Piece, root: Node3D) -> void:
	var lie := func(x: float, z: float) -> float: return over(p, x, z)
	var cloth := MeshKit.new()
	CoupleLooks.picnic_cloth(cloth, lie)
	# A cloth on the ground has no shadow of its own.
	base._mesh(root, cloth.commit()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var k := MeshKit.new()
	CoupleLooks.picnic_basket(k, lie, spots(p))
	base._mesh(root, k.commit())
	# To look at, not to trip over: it takes the look but no feet.
	var pick := Area3D.new()
	pick.collision_layer = Trees.PICK_LAYER
	pick.collision_mask = 0
	pick.monitoring = false
	pick.set_meta("piece", p.id)
	root.add_child(pick)
	for i in 5:
		for j in 4:
			var at := Vector3((i - 2) * SIZE.x / 5.0, 0, (j - 1.5) * SIZE.z / 4.0)
			_box(pick, Vector3(at.x, over(p, at.x, at.z, 0.25) + 0.01, at.z), Vector3(SIZE.x / 5.0, 0.07, SIZE.z / 4.0))
	_box(pick, BASKET + Vector3(0, over(p, BASKET.x, BASKET.z) + 0.22, 0), Vector3(0.5, 0.40, 0.38))


static func _box(on: Area3D, at: Vector3, size: Vector3) -> void:
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	col.shape = box
	col.position = at
	on.add_child(col)


## Sitting on it, food in reach is still food: plates and what's in the paw work as at a table.
static func hands(h: Hands, delta: float, piece: Base.Piece) -> bool:
	if piece == null or not is_one(piece.kind):
		return false
	var aimed := h.aimed_piece()
	if aimed != piece:
		return false
	return h.cooking.use(aimed, delta)
