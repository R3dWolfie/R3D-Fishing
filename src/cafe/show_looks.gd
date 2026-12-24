class_name ShowLooks
## The little stage: a round floor of planks, a curtain on a brass rail, a night sky for a back wall,
## shell lamps along the edge and a straw hat for the coins. It fits under any roof.

const ROUND := 1.22                 # the floor you stand on. Nothing sticks out of the 2.68 m square
const HIGH := 0.24
const RAIL := 2.30
const RAIL_R := 1.05
const REACH := 1.98                 # radians from the middle of the front to the posts at the sides
const LAMPS := [-1.20, -0.90, -0.60, -0.30, 0.0, 0.30, 0.60, 0.90, 1.20]      # round the edge, before the curtain
const HAT := Vector3(1.09, 0.0, 1.09)      # on the ground at a corner, out of the curtain's way

const OAK := Color("c98d5e")
const PALE := Color("e6b984")
const BARK := Color("7c5140")
const BRASS := Color("eec15f")
const VELVET := Color("cc455c")
const NIGHT := Color("3f4a86")
const CREAM := Color("fdf0d6")
const STRAW := Color("ecc987")

static var _mesh := {}
static var _mats := {}


static func _cached(key: String, build_it: Callable, soft := true) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		if soft:
			k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


## `a` goes round from the middle of the front.
static func _at(a: float, r: float, y: float) -> Vector3:
	return Vector3(sin(a) * r, y, cos(a) * r)


## For the hammer and the icon: everything in one, the curtain half open.
static func build(k: MeshKit, kind: String) -> bool:
	if kind != CafeShow.KIND:
		return false
	_floor(k)
	_frame(k)
	k.soften()
	_wall(k)
	for s: float in [-1.0, 1.0]:
		var steps := 26
		for i in steps:
			var p := _at((REACH - 0.62 + 0.62 * i / steps) * s, RAIL_R + 0.05 * sin(i * 1.9), HIGH + 0.01)
			var q := _at((REACH - 0.62 + 0.62 * (i + 1) / steps) * s, RAIL_R + 0.05 * sin((i + 1) * 1.9), HIGH + 0.01)
			k.fin(p, q, q + Vector3.UP * 2.03, VELVET.darkened(0.16 * float(i % 3 == 0)))
			k.fin(p, q + Vector3.UP * 2.03, p + Vector3.UP * 2.03, VELVET.darkened(0.16 * float(i % 3 == 0)))
	for odd in 2:
		_lamps(k, odd)
	_hat(k)
	return true


static func _floor(k: MeshKit) -> void:
	ScoopLooks._turned(k, Vector3.ZERO, [[0.0, 1.12], [0.0, 1.22], [0.03, 1.25], [0.15, 1.25], [0.205, 1.245], [HIGH, ROUND]], OAK.darkened(0.12), 44)
	# Planks like slices, two woods in turn, with a pale star in the middle.
	ScoopLooks._turned(k, Vector3.ZERO, [[HIGH, ROUND], [HIGH, 0.46]], PALE, 44, func(_i: int, s: int) -> Color: return PALE if (s / 2) % 2 else PALE.darkened(0.09))
	ScoopLooks._turned(k, Vector3.ZERO, [[HIGH, 0.46], [HIGH, 0.40]], BRASS, 44)
	ScoopLooks._turned(k, Vector3.ZERO, [[HIGH, 0.40], [HIGH, 0.0]], OAK, 44, func(_i: int, s: int) -> Color: return CREAM if (s / 4) % 2 else OAK.lightened(0.12))
	# Little arches of cloth round the foot of it.
	for i in 22:
		var a := TAU * i / 22.0
		var c := VELVET if i % 2 else CREAM
		k.blob(_at(a, 1.185, 0.112), Vector3(0.152, 0.092, 0.152), c, 6, 12)
	k.hoop(Vector3(0, 0.212, 0), 1.238, 0.020, BRASS, Basis.IDENTITY, 44, 7)


static func _frame(k: MeshKit) -> void:
	k.hoop(Vector3(0, RAIL, 0), RAIL_R, 0.024, BRASS, Basis.IDENTITY, 48, 8)
	for a: float in [REACH, -REACH, PI]:
		var foot := _at(a, RAIL_R + (0.075 if a == PI else 0.02), HIGH - 0.02)
		k.rod(foot, foot + Vector3.UP * (RAIL - HIGH + 0.05), 0.036, 0.030, 11, OAK.darkened(0.08))
		k.blob(foot + Vector3.UP * 0.05, Vector3(0.062, 0.050, 0.062), BRASS, 6, 12)
		k.blob(foot + Vector3.UP * (RAIL - HIGH + 0.075), Vector3.ONE * 0.050, BRASS, 7, 12)
	# The short curtain along the rail: round tongues with a gold bead on each.
	var many := 22
	for i in many:
		var a := TAU * (i + 0.5) / many
		var wide := TAU / many * RAIL_R
		var turn := Basis(Vector3.UP, a)
		var c := VELVET if i % 2 else VELVET.lightened(0.10)
		var top := _at(a, RAIL_R + 0.030, RAIL + 0.028)
		k.blob(top - Vector3.UP * 0.080, Vector3(wide * 0.54, 0.120, 0.030), c, 7, 14)
		k.blob(top - Vector3.UP * 0.010, Vector3(wide * 0.55, 0.040, 0.036), c, 5, 12)
		k.blob(top - Vector3.UP * 0.205 + turn * Vector3(0, 0, 0.004), Vector3.ONE * 0.018, BRASS, 5, 8)
	# A shell over the middle.
	CafeLooks.scallop(k, _at(0.0, RAIL_R + 0.075, RAIL - 0.045), 0.150, 0.034, BRASS.lightened(0.18))


## The night on a cloth: always there, behind whoever plays.
static func _wall(k: MeshKit) -> void:
	var steps := 30
	var from := REACH
	var to := TAU - REACH
	for i in steps:
		var a := lerpf(from, to, float(i) / steps)
		var b := lerpf(from, to, float(i + 1) / steps)
		var ra := RAIL_R - 0.012 + 0.016 * sin(i * 1.4)
		var rb := RAIL_R - 0.012 + 0.016 * sin((i + 1) * 1.4)
		for j in 14:
			var y0 := HIGH + 0.012 + 2.03 * j / 14.0
			var y1 := HIGH + 0.012 + 2.03 * (j + 1) / 14.0
			var c := NIGHT.lightened(0.16 * (1.0 - j / 13.0)).lerp(Color("9a70ac"), 0.60 * maxf(0.0, 1.0 - j / 6.0))
			k.fin(_at(a, ra, y0), _at(b, rb, y0), _at(b, rb, y1), c)
			k.fin(_at(a, ra, y0), _at(b, rb, y1), _at(a, ra, y1), c)
	# A moon and stars sewn on, on the side people see.
	var stars := [[2.45, 1.75, 0.050], [2.72, 2.05, 0.034], [2.62, 1.30, 0.030], [2.98, 1.62, 0.040], [3.30, 2.02, 0.046], [3.52, 1.42, 0.032], [3.92, 1.98, 0.036], [4.05, 1.22, 0.028], [2.28, 1.12, 0.028]]
	for row: Array in stars:
		_star(k, _at(row[0], RAIL_R - 0.045, row[1]), row[2], atan2(-sin(row[0]), -cos(row[0])))
	var moon := _at(3.72, RAIL_R - 0.050, 1.74)
	var turn := Basis(Vector3.UP, atan2(-sin(3.72), -cos(3.72)))
	k.blob(moon, Vector3(0.135, 0.135, 0.135) * 1.0, CREAM, 8, 16)
	k.blob(moon + turn * Vector3(0.060, 0.030, 0.062), Vector3.ONE * 0.112, NIGHT.lightened(0.05), 8, 16)


static func _star(k: MeshKit, at: Vector3, r: float, yaw: float, col := CREAM) -> void:
	var turn := Basis(Vector3.UP, yaw)
	for i in 5:
		var a := TAU * i / 5.0
		var b := TAU * (i + 1) / 5.0
		var tip := turn * Vector3(sin(a), cos(a), 0) * r
		var dent := turn * Vector3(sin((a + b) * 0.5), cos((a + b) * 0.5), 0) * r * 0.52
		var last := turn * Vector3(sin((a * 2.0 - b + a) * 0.5), cos((a * 2.0 - b + a) * 0.5), 0) * r * 0.52
		var out := turn * Vector3(0, 0, r * 0.35)
		k.fin(at + out, at + last, at + tip, col)
		k.fin(at + out, at + tip, at + dent, col)


## Shell cups that throw their light up at whoever plays. Every other one, so they can take turns.
static func _lamps(k: MeshKit, odd: int) -> void:
	for i in LAMPS.size():
		if i % 2 != odd:
			continue
		var a: float = LAMPS[i]
		var at := _at(a, 1.158, HIGH)
		var turn := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.35)
		k.rod(at, at + Vector3.UP * 0.030, 0.034, 0.028, 9, BRASS)
		for j in 7:
			var b := -1.25 + 2.5 * j / 6.0
			k.rod(at + Vector3.UP * 0.030, at + Vector3.UP * 0.035 + turn * Vector3(sin(b) * 0.078, 0.082 * cos(b) + 0.012, 0.016), 0.014, 0.024, 6, Color("f7c3b0") if j % 2 else Color("fbdccd"))
		k.blob(at + Vector3.UP * 0.058 - turn.z * 0.026, Vector3(0.036, 0.038, 0.036), MeshKit.glow(Color("ffd98c"), 0.95), 7, 11)


static func lamps(odd: int) -> ArrayMesh:
	return _cached("lamps%d" % odd, func(k: MeshKit) -> void: _lamps(k, odd))


## Paper lanterns that come on along the rail when three play together.
static func lanterns() -> ArrayMesh:
	return _cached("lanterns", func(k: MeshKit) -> void:
		for i in 9:
			var a := lerpf(-1.55, 1.55, i / 8.0)
			var at := _at(a, RAIL_R - 0.09, RAIL - 0.24 - 0.035 * (i % 2))
			var c: Color = [Color("ffcf8a"), Color("ff9f8a"), Color("a8e0cb"), Color("ffe9a8")][i % 4]
			k.rod(at + Vector3.UP * 0.062, Vector3(at.x, RAIL, at.z), 0.004, 0.004, 4, BARK)
			k.blob(at, Vector3(0.062, 0.056, 0.062), MeshKit.glow(c, 0.8), 7, 12)
			for y: float in [-0.052, 0.052]:
				k.rod(at + Vector3.UP * (y - 0.006), at + Vector3.UP * (y + 0.006), 0.026, 0.026, 9, BRASS))


## Drifting paper stars, for a whole band.
static func paper_star() -> ArrayMesh:
	return _cached("paper_star", func(k: MeshKit) -> void: _star(k, Vector3.ZERO, 0.044, 0.0, MeshKit.glow(Color("ffe6a0"), 0.55)), false)


static func _hat(k: MeshKit) -> void:
	# Upside down, with a ribbon.
	ScoopLooks._turned(k, HAT, [[0.0, 0.0], [0.0, 0.080], [0.02, 0.098], [0.085, 0.112], [0.094, 0.188], [0.106, 0.195], [0.104, 0.112], [0.030, 0.089], [0.024, 0.0]], STRAW, 24)
	k.hoop(HAT + Vector3.UP * 0.062, 0.110, 0.012, VELVET, Basis.IDENTITY, 24, 6)


static func coins(n: int) -> ArrayMesh:
	return _cached("coins%d" % n, func(k: MeshKit) -> void:
		for i in n:
			var a := i * 2.4
			var r := 0.066 * sqrt(float(i % 7) / 6.0)
			var at := HAT + Vector3(cos(a) * r, 0.034 + 0.0125 * (i / 2), sin(a) * r)
			var lean := Basis(Vector3(cos(a * 1.7), 0, sin(a * 1.7)), 0.28 * float(i % 3))
			k.rod(at - lean.y * 0.006, at + lean.y * 0.006, 0.030, 0.030, 12, Color("f6cd5a") if i % 2 else Color("ffdf86")))


static func body() -> ArrayMesh:
	return _cached("body", func(k: MeshKit) -> void:
		_floor(k)
		_frame(k)
		_hat(k))


static func wall() -> ArrayMesh:
	return _cached("wall", func(k: MeshKit) -> void: _wall(k), false)


## Both halves of the curtain. Its corners are numbers for shaders/show_curtain.gdshader.
static func curtain() -> ArrayMesh:
	if not _mesh.has("curtain"):
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var wide := 132
		var high := 12
		for s: float in [-1.0, 1.0]:
			for i in wide:
				for j in high:
					var q: Array = [Vector3(float(i) / wide, float(j) / high, s), Vector3(float(i + 1) / wide, float(j) / high, s), Vector3(float(i + 1) / wide, float(j + 1) / high, s), Vector3(float(i) / wide, float(j + 1) / high, s)]
					for n: int in ([0, 1, 2, 0, 2, 3] if s < 0.0 else [0, 2, 1, 0, 3, 2]):
						verts.append(q[n])
						norms.append(Vector3.UP)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_mesh["curtain"] = mesh
	return _mesh["curtain"]


static func _mat(key: String, shader: Shader) -> ShaderMaterial:
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = shader
		_mats[key] = m
	return _mats[key]


static func furnish(base: Base, p: Base.Piece, root: Node3D, solid: StaticBody3D) -> void:
	if p.kind != CafeShow.KIND:
		return
	base._mesh(root, body())
	base._mesh(root, wall())
	var cloth := base._mesh(root, curtain(), _mat("curtain", preload("res://shaders/show_curtain.gdshader")))
	cloth.custom_aabb = AABB(Vector3(-1.35, 0, -1.35), Vector3(2.7, 2.45, 2.7))
	p.parts["curtain"] = cloth
	for odd in 2:
		p.parts["lamps%d" % odd] = base._mesh(root, lamps(odd), _mat("lamps", preload("res://shaders/show_lamps.gdshader")))
	# A round floor to step onto, and a back wall nobody walks through.
	var hull := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for i in 20:
		var a := TAU * i / 20.0
		points.append(_at(a, 1.27, 0.0))
		points.append(_at(a, ROUND, HIGH))
	hull.points = points
	var col := CollisionShape3D.new()
	col.shape = hull
	solid.add_child(col)
	for i in 7:
		var a := lerpf(REACH, TAU - REACH, (i + 0.5) / 7.0)
		base._block(solid, _at(a, RAIL_R + 0.01, HIGH + 1.0), Vector3(0.40, 2.0, 0.06), Basis(Vector3.UP, a))
