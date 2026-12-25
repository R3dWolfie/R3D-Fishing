class_name GreatFog
extends Node3D
## What players have built along her way that night. The ride is lifted over it (GreatFlight). Where that can't be,
## because she comes out of the sea right there or lies in it, a bank of fog stands round it while she passes, so
## nobody sees her go through a house. The host says what stands where before she's called; the rest is worked out
## with her movements, the same on every computer.

const T := preload("res://src/great/great_times.gd")
const CELL := 6.0
const MOST := 300                     # places the host tells about
const NEAR := 95.0                    # from her way: further off nothing can be touched
const HEAD_DOWN := 25.0               # so far her chin hangs below the middle of her head
const WIDE := 30.0                    # and half as wide she is there
const BANKS := 24

static var roofs := PackedVector3Array()      # x, z and how high something stands there
static var banks: Array = []                  # [act, from second, to second, x, z, how high]
static var _found := {}                       # which acts we've looked through

var coarse := false
var _nodes := {}                              # which bank -> its puffs


## Host: what stands at sea or by the shore where she comes by.
static func survey(world: World) -> PackedVector3Array:
	var tops := {}
	for p: Base.Piece in world.base.pieces.values():
		var size: Vector3 = Pieces.LIST[p.kind].get("size", Vector3(3, 2.6, 3))
		var top := p.pos.y + maxf(size.y, 0.5)
		if top < 3.2:
			continue                           # a raft or a deck: she goes over that anyway
		var c := Vector2i(roundi(p.pos.x / CELL), roundi(p.pos.z / CELL))
		tops[c] = maxf(tops.get(c, 0.0), top)
	var cells: Array = tops.keys()
	cells.sort()
	var out := PackedVector3Array()
	for c: Vector2i in cells:
		if out.size() < MOST:
			out.append(Vector3(c.x * CELL, c.y * CELL, minf(tops[c], 60.0)))
	return out


## What the host said counts from now on. What was worked out for other houses is forgotten.
static func use(list: PackedVector3Array) -> void:
	if list == roofs:
		return
	roofs = list
	banks = []
	_found = {}
	GreatMotion.forget([T.Act.RIDE * 10, T.Act.BYE * 10 + 1])


static func roofs_ok(list: Variant) -> bool:
	if list is not PackedVector3Array or list.size() > MOST:
		return false
	for r: Vector3 in list:
		if not r.is_finite() or absf(r.x) > 600.0 or absf(r.y) > 600.0 or r.z < 0.0 or r.z > 60.0:
			return false
	return true


## Goes through one act and notes where she'd touch something, and from when to when. On a thread.
static func look_through(act: int, m: GreatMotion) -> void:
	if roofs.is_empty() or _found.has(act):
		return
	_found[act] = true
	# Houses that stand together get one bank.
	var spots: Array = []                      # x, z, how high, how wide
	for r in roofs:
		var there := -1
		for i in spots.size():
			if Vector2(spots[i][0], spots[i][1]).distance_to(Vector2(r.x, r.y)) < 22.0:
				there = i
				break
		if there < 0:
			spots.append([r.x, r.y, r.z])
		else:
			spots[there][2] = maxf(spots[there][2], r.z)
	var out: Array = []
	for spot: Array in spots:
		var at := Vector2(spot[0], spot[1])
		var from := INF
		var to := -INF
		for n in range(0, m.frames, 9):
			var t := m.begin + n * GreatMotion.STEP * GreatMotion.KEEP
			if touches(m, n, at, spot[2]):
				from = minf(from, t)
				to = maxf(to, t)
		if to >= from:
			out.append([act, from, to, at.x, at.y, spot[2]])
	out.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1])
	banks = banks + out.slice(0, BANKS)


## Is any of her in that house, in that frame? `n` counts the kept frames.
static func touches(m: GreatMotion, n: int, at: Vector2, top: float, room := 6.0) -> bool:
	var h := m.heads[n]
	var ahead := Vector2(-h.basis.z.x, -h.basis.z.z)
	var middle := Vector2(h.origin.x, h.origin.z)
	var along := clampf((at - middle).dot(ahead) / maxf(ahead.length_squared(), 0.01), -20.0, 72.0)
	var spot := h.origin - h.basis.z * along
	var half := lerpf(HEAD_DOWN, 8.0, smoothstep(10.0, 72.0, along))
	if spot.y - half < top and spot.y + half > 0.0 and (at - middle - ahead * along).length() < lerpf(WIDE, 8.0, smoothstep(10.0, 72.0, along)) + room:
		return true
	for i in range(3, GreatBody.BONES - 2):
		var p := m.bones[n * GreatBody.BONES + i]
		var r: float = m.thick[i]
		if p.y - r < top and p.y + r > 0.0 and absf(p.x - at.x) < r + room and absf(p.z - at.y) < r + room and Vector2(p.x - at.x, p.z - at.y).length() < r + room:
			return true
	return false


# ------------------------------------------------------------------ to look at

func _ready() -> void:
	name = "Fog"


## A bank comes up well before she's there and thins when she has passed.
func show_state(act: int, t: float) -> void:
	for i in banks.size():
		var b: Array = banks[i]
		var much := 0.0
		if act == b[0]:
			much = T.between(t, b[1] - 9.0, b[1] - 1.5, b[2] + 1.5, b[2] + 8.0)
			if b[1] < 2.0:
				much = 1.0 - smoothstep(b[2] + 1.5, b[2] + 8.0, t)
		if much <= 0.0:
			if _nodes.has(i):
				_nodes[i].hide()
			continue
		if not _nodes.has(i):
			_nodes[i] = _bank(Vector3(b[3], 0, b[4]), b[5], i)
		_nodes[i].show()
		(_nodes[i].material_override as ShaderMaterial).set_shader_parameter("much", much)


func _bank(at: Vector3, high: float, number: int) -> MultiMeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 900 + number
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	many.mesh = quad
	many.instance_count = 16 if coarse else 34
	for i in many.instance_count:
		var a := rng.randf() * TAU
		var far := sqrt(rng.randf()) * 34.0
		var wide := rng.randf_range(16.0, 30.0)
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, at + Vector3(cos(a) * far, rng.randf_range(-3.0, high + 7.0), sin(a) * far)))
		many.set_instance_custom_data(i, Color(rng.randf(), wide / 200.0, rng.randf(), rng.randf()))
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/great_cloud.gdshader")
	mat.render_priority = 9
	mat.set_shader_parameter("head", Vector4(0, 9000, 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = many
	node.material_override = mat
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(at - Vector3(90, 40, 90), Vector3(180, 140, 180))
	node.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(node)
	return node
