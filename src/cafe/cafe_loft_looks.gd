class_name CafeLoftLooks
## The balcony and its little table. Everything on it is round: posts, rail, steps, and the row of
## shells under its edge.

const T := 0.2                       # how thick the floor is
const WOOD := CafeLooks.WOOD
const HONEY := CafeLooks.HONEY
const BARK := CafeLooks.BARK
const CREAM := CafeLooks.CREAM
const MINT := CafeLooks.MINT
const CORAL := CafeLooks.CORAL
const RAIL_TOP := 0.98
const STEPS := 9


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		CafeLoft.KIND:
			_floor(k)
			_legs(k)
			_rail(k)
			_stair(k)
		CafeLoft.TABLE:
			_table(k)
		_:
			return false
	return true


## Once round the edge, from the right front corner by the back to the left one, and along the front.
static func edge(inset := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	var r := CafeLoft.ROUND - inset
	var front := CafeLoft.FRONT - inset
	var corner := 0.3 - inset * 0.5
	for i in 5:
		var a := PI * 0.5 * (1.0 - i / 4.0)
		out.append(Vector2(r - corner + cos(a) * corner, front - corner + sin(a) * corner))
	for i in 25:
		var a := -PI * i / 24.0
		out.append(Vector2(cos(a), sin(a)) * r)
	for i in 5:
		var a := PI - PI * 0.5 * i / 4.0
		out.append(Vector2(-r + corner + cos(a) * corner, front - corner + sin(a) * corner))
	return out


static func _floor(k: MeshKit) -> void:
	var y := CafeLoft.HIGH
	var rings: Array[PackedVector3Array] = []
	for row: Array in [[0.10, -T], [0.02, -T + 0.03], [0.0, -T * 0.5], [0.02, -0.035], [0.055, 0.0]]:
		var ring := PackedVector3Array()
		for p: Vector2 in edge(row[0]):
			ring.append(Vector3(p.x, y + row[1], p.y))
		rings.append(ring)
	var mid := Vector3(0, y - T * 0.5, -1.0)
	for i in rings.size() - 1:
		for j in rings[i].size():
			var n := (j + 1) % rings[i].size()
			k.quad_out(rings[i][j], rings[i][n], rings[i + 1][n], rings[i + 1][j], BARK.lightened(0.14) if i < 3 else HONEY.lightened(0.05), mid)
	# Boards on top, from front to back, and a light ceiling with beams for whoever sits below.
	var wide := CafeLoft.ROUND - 0.055
	var boards := 14
	for i in boards:
		var x0 := lerpf(-wide, wide, float(i) / boards)
		var x1 := lerpf(-wide, wide, float(i + 1) / boards)
		var tone: Color = [HONEY, HONEY.lightened(0.09), HONEY.darkened(0.06)][i % 3]
		var bits := 3
		for b in bits:
			var a := lerpf(x0, x1, float(b) / bits)
			var c := lerpf(x0, x1, float(b + 1) / bits)
			var za := -sqrt(maxf(0.0, wide * wide - a * a))
			var zc := -sqrt(maxf(0.0, wide * wide - c * c))
			var fa := _front(a, 0.055)
			var fc := _front(c, 0.055)
			k.tri_out(Vector3(a, y, za), Vector3(c, y, zc), Vector3(c, y, fc), tone, mid)
			k.tri_out(Vector3(a, y, za), Vector3(c, y, fc), Vector3(a, y, fa), tone, mid)
			za = -sqrt(maxf(0.0, (wide - 0.045) ** 2 - minf(absf(a), wide - 0.045) ** 2))
			zc = -sqrt(maxf(0.0, (wide - 0.045) ** 2 - minf(absf(c), wide - 0.045) ** 2))
			fa = _front(a, 0.1)
			fc = _front(c, 0.1)
			k.tri_out(Vector3(a, y - T, za), Vector3(c, y - T, zc), Vector3(c, y - T, fc), CREAM.darkened(0.04 * (i % 2)), mid)
			k.tri_out(Vector3(a, y - T, za), Vector3(c, y - T, fc), Vector3(a, y - T, fa), CREAM.darkened(0.04 * (i % 2)), mid)
		if i > 0:
			var end := -sqrt(maxf(0.0, wide * wide - x0 * x0)) + 0.03
			var tip := _front(x0, 0.055) - 0.03
			k.box(Vector3(x0, y - 0.004, (end + tip) * 0.5), Vector3(0.022, 0.014, tip - end), WOOD.darkened(0.12))
	for z: float in [-1.9, -0.6, 0.5]:
		var reach := minf(CafeLoft.ROUND - 0.2, sqrt(maxf(0.0, (CafeLoft.ROUND - 0.2) ** 2 - minf(z, 0.0) ** 2)))
		k.rod(Vector3(-reach, y - T - 0.03, z), Vector3(reach, y - T - 0.03, z), 0.07, 0.07, 9, WOOD)
	# Shells along the front, and warm little lamps between them.
	var n := 13
	for i in n:
		var x := lerpf(-2.85, 2.85, float(i) / (n - 1))
		if i % 2 == 0:
			CafeLooks.scallop(k, Vector3(x, y - T - 0.02, CafeLoft.FRONT + 0.005), 0.17, 0.035, CORAL.lightened(0.12) if i % 4 == 0 else CREAM, Basis(Vector3.BACK, PI))
		else:
			k.rod(Vector3(x, y - T * 0.8, CafeLoft.FRONT - 0.02), Vector3(x, y - T - 0.10, CafeLoft.FRONT - 0.02), 0.012, 0.012, 5, BARK)
			k.blob(Vector3(x, y - T - 0.16, CafeLoft.FRONT - 0.02), Vector3(0.055, 0.07, 0.055), MeshKit.glow(Color("ffd587"), 0.9), 6, 10)


static func _front(x: float, inset: float) -> float:
	var over := absf(x) - (CafeLoft.ROUND - 0.3)
	return CafeLoft.FRONT - inset - (0.0 if over <= 0.0 else 0.3 - sqrt(maxf(0.0, 0.09 - minf(over, 0.3) ** 2)))


static func _legs(k: MeshKit) -> void:
	for p: Vector2 in CafeLoft.POSTS:
		var foot := Vector3(p.x, 0, p.y)
		k.blob(foot + Vector3.UP * 0.07, Vector3(0.21, 0.09, 0.21), BARK, 6, 14)
		k.rod(foot + Vector3.UP * 0.08, foot + Vector3.UP * (CafeLoft.HIGH - T), 0.135, 0.115, 14, WOOD)
		k.blob(foot + Vector3.UP * 0.62, Vector3(0.165, 0.06, 0.165), MINT, 5, 14)
		k.blob(foot + Vector3.UP * (CafeLoft.HIGH - T - 0.07), Vector3(0.23, 0.12, 0.23), HONEY, 6, 14)


## Where the rail goes: all round, open where the stair comes up.
static func rail_lines() -> Array:
	var ring := edge(0.1)
	var y := CafeLoft.HIGH
	var long: Array[Vector3] = []
	long.append(Vector3(CafeLoft.STAIR.x + CafeLoft.STAIR.y + 0.03, y, CafeLoft.FRONT - 0.1))
	for p: Vector2 in ring:
		if p.y < CafeLoft.FRONT - 0.11 or p.x < 0.0 or p.x > long[0].x:
			long.append(Vector3(p.x, y, p.y))
	long.append(Vector3(CafeLoft.STAIR.x - CafeLoft.STAIR.y - 0.03, y, CafeLoft.FRONT - 0.1))
	return long


static func _rail(k: MeshKit) -> void:
	var line: Array[Vector3] = []
	line.assign(rail_lines())
	for h: Array in [[RAIL_TOP, 0.062, HONEY], [0.14, 0.035, WOOD]]:
		var up: Array[Vector3] = []
		for p: Vector3 in line:
			up.append(p + Vector3.UP * h[0])
		Homely._path(k, up, h[1], h[2])
	# Round little columns every 36 cm, a post where it ends.
	var left := 0.0
	for i in line.size() - 1:
		var length := line[i].distance_to(line[i + 1])
		while left < length:
			var p := line[i].lerp(line[i + 1], left / length)
			k.rod(p + Vector3.UP * 0.02, p + Vector3.UP * RAIL_TOP, 0.028, 0.028, 7, CREAM)
			k.blob(p + Vector3.UP * 0.52, Vector3(0.062, 0.12, 0.062), CREAM, 6, 9)
			left += 0.36
		left -= length
	for p: Vector3 in [line[0], line[-1]]:
		_knob(k, p, RAIL_TOP + 0.08)


static func _knob(k: MeshKit, at: Vector3, tall: float) -> void:
	k.rod(at, at + Vector3.UP * tall, 0.075, 0.065, 11, WOOD)
	k.blob(at + Vector3.UP * (tall + 0.06), Vector3.ONE * 0.105, MINT, 7, 13)


static func _stair(k: MeshKit) -> void:
	var run := CafeLoft.FOOT - CafeLoft.FRONT
	var x := CafeLoft.STAIR.x
	var half := CafeLoft.STAIR.y
	for i in STEPS:
		var t := (i + 1.0) / (STEPS + 1.0)
		var z := CafeLoft.FOOT - run * (i + 0.5) / STEPS
		Homely._soft(k, Vector3(x, t * CafeLoft.HIGH - 0.05, z), Vector3(half * 2.0, 0.11, run / STEPS + 0.07), 0.045, HONEY if i % 2 else HONEY.lightened(0.09))
		# Closed at the sides with boards that get shorter towards the foot.
		for s: float in [-1.0, 1.0]:
			var tall := t * CafeLoft.HIGH - 0.09
			k.box(Vector3(x + s * (half - 0.05), tall * 0.5, z), Vector3(0.06, tall, run / STEPS - 0.012), CREAM if i % 2 else CREAM.darkened(0.06))
		k.box(Vector3(x, t * CafeLoft.HIGH - 0.14, z - run / STEPS * 0.5 + 0.02), Vector3(half * 2.0 - 0.14, 0.24, 0.03), WOOD.darkened(0.05))
	for s: float in [-1.0, 1.0]:
		var side := x + s * (half + 0.03)
		var foot := Vector3(side, 0, CafeLoft.FOOT - 0.06)
		var head := Vector3(side, CafeLoft.HIGH, CafeLoft.FRONT - 0.1)
		_knob(k, foot, 0.98)
		k.rod(foot + Vector3(0, 0.10, 0), head + Vector3(0, -0.02, 0), 0.075, 0.075, 10, WOOD)
		k.rod(foot + Vector3.UP * 0.94, head + Vector3.UP * RAIL_TOP, 0.055, 0.055, 9, HONEY)
		for i in range(1, 7):
			var p := foot.lerp(head, i / 7.0)
			k.rod(p + Vector3.UP * 0.08, p + Vector3.UP * 0.94, 0.028, 0.028, 7, CREAM)
			k.blob(p + Vector3.UP * 0.5, Vector3(0.058, 0.11, 0.058), CREAM, 6, 9)


## One leg on a round foot, for a small floor.
static func _table(k: MeshKit) -> void:
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.29, 0.0), Vector2(0.33, 0.035), Vector2(0.27, 0.08), Vector2(0.10, 0.13),
		Vector2(0.065, 0.22), Vector2(0.10, 0.40), Vector2(0.062, 0.56), Vector2(0.09, 0.70), Vector2(0.20, 0.755)], MINT.darkened(0.08), 1.0, 20)
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.0, 0.752), Vector2(0.40, 0.752), Vector2(0.475, 0.778), Vector2(0.5, 0.815), Vector2(0.482, 0.852), Vector2(0.45, 0.873), Vector2(0.0, 0.873)], WOOD, 1.0, 28)
	Homely._hoop(k, Vector3.UP * 0.872, 0.43, 0.012, CREAM, Basis.IDENTITY, 28)


# ------------------------------------------------------------------ the solid parts

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, Pieces.plain(p.kind))
	if p.kind == CafeLoft.TABLE:
		KitchenLooks._round_shape(body, Vector3(0, 0.81, 0), 0.49, 0.12)
		KitchenLooks._round_shape(body, Vector3(0, 0.38, 0), 0.13, 0.76)
		return
	var slab := PackedVector3Array()
	for q: Vector2 in edge():
		slab.append(Vector3(q.x, CafeLoft.HIGH, q.y))
		slab.append(Vector3(q.x, CafeLoft.HIGH - T, q.y))
	_solid(body, slab)
	for post: Vector2 in CafeLoft.POSTS:
		base._block(body, Vector3(post.x, CafeLoft.HIGH * 0.5, post.y), Vector3(0.24, CafeLoft.HIGH, 0.24))
	var line := rail_lines()
	for i in line.size() - 1:
		_fence(base, body, line[i], line[i + 1])
	var x := CafeLoft.STAIR.x
	var half := CafeLoft.STAIR.y
	var wedge := PackedVector3Array()
	for s: float in [-half, half]:
		wedge.append_array(PackedVector3Array([Vector3(x + s, 0, CafeLoft.FOOT), Vector3(x + s, 0, CafeLoft.FRONT), Vector3(x + s, CafeLoft.HIGH, CafeLoft.FRONT), Vector3(x + s, CafeLoft.HIGH - 0.01, CafeLoft.FRONT - 0.02)]))
	_solid(body, wedge)
	for s: float in [-1.0, 1.0]:
		_fence(base, body, Vector3(x + s * (half + 0.04), 0, CafeLoft.FOOT - 0.06), Vector3(x + s * (half + 0.04), CafeLoft.HIGH, CafeLoft.FRONT - 0.1))


static func _solid(body: StaticBody3D, points: PackedVector3Array) -> void:
	var shape := ConvexPolygonShape3D.new()
	shape.points = points
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)


static func _fence(_base: Base, body: StaticBody3D, a: Vector3, b: Vector3) -> void:
	if a.distance_to(b) < 0.02:
		return
	var side := (b - a).cross(Vector3.UP).normalized() * 0.05
	var points := PackedVector3Array()
	for end: Vector3 in [a, b]:
		for s: float in [-1.0, 1.0]:
			points.append(end + side * s)
			points.append(end + side * s + Vector3.UP * (RAIL_TOP + 0.04))
	_solid(body, points)
