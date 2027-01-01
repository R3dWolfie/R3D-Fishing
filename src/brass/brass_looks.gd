class_name BrassLooks
extends RefCounted
## What is turned on the lathe and carved on the router, each centred on its foot with its front along +Z, and the
## tools for it: a chisel, a brush, two clamps with a dial, shavings and dust.

const DARK := Color("3a2b2e")
const BARK := Color("7a5040")
const CORAL := Color("e8705c")
const CREAM := Color("fbeccd")
const TEAL := Color("5fa8a3")
const STEEL := Color("aab3bf")
const HONEY := Color("e2b27a")
const WAX := Color("fbf1dc")

static var _made := {}


static func cached(key: String, fill: Callable, most := 0.92) -> ArrayMesh:
	if not _made.has(key):
		if _made.size() > 400:
			_made.clear()
		var k := MeshKit.new()
		fill.call(k)
		k.soften(most)
		_made[key] = k.commit()
	return _made[key]


# ------------------------------------------------------------------ the things

static func mesh(model: String, flower: String) -> ArrayMesh:
	return cached("%s %s" % [model, flower], func(k: MeshKit) -> void:
		for part: Array in parts(model):
			_add(k, part[1].bind(BrassData.color(model, flower), trim(model, flower)), part[2])
		if model == "top":                       # it lies on its side until somebody spins it
			_turn(k, Basis(Vector3.BACK, LEAN))
		_to_ground(k))


const LEAN := 0.77                  # of a top that doesn't spin


## The second colour: bare wood beside a flower's, something darker beside bare wood, copper in brass.
static func trim(model: String, flower: String) -> Color:
	if BrassData.metal(model):
		return Color("b97f38")
	return Color("a8713f") if flower == PrintData.PLAIN else Color(BrassData.WOOD[1])


## [[name, fill(k, colour, trim), where]]: what moves by itself at home is a part of its own.
static func parts(model: String) -> Array:
	match model:
		"top": return [["all", _top, Vector3.ZERO]]
		"pawn": return [["all", _pawn, Vector3.ZERO]]
		"eggcup": return [["all", _eggcup, Vector3.ZERO]]
		"bowl": return [["all", _bowl, Vector3.ZERO]]
		"holder": return [["all", _holder, Vector3.ZERO]]
		"bell": return [["all", _bell, Vector3.ZERO]]
		"rocker": return [["all", _rocker, Vector3.ZERO]]
		"fishsign": return [["all", _fishsign, Vector3.ZERO]]
		"box": return [["all", _box, Vector3.ZERO], ["lid", _lid, LID]]
		"number": return [["all", _number, Vector3.ZERO]]
	return []


static func part(model: String, name_: String, flower: String) -> ArrayMesh:
	return cached("%s/%s %s" % [model, name_, flower], func(k: MeshKit) -> void:
		for one: Array in parts(model):
			if one[0] == name_:
				one[1].call(k, BrassData.color(model, flower), trim(model, flower)))


static func _add(k: MeshKit, fill: Callable, at: Vector3) -> void:
	var from := k.verts.size()
	fill.call(k)
	for i in range(from, k.verts.size()):
		k.verts[i] += at


static func _turn(k: MeshKit, turn: Basis) -> void:
	for i in k.verts.size():
		k.verts[i] = turn * k.verts[i]
		k.norms[i] = turn * k.norms[i]


static func _to_ground(k: MeshKit) -> void:
	var low := INF
	var from := Vector2.INF
	var to := -Vector2.INF
	for v: Vector3 in k.verts:
		low = minf(low, v.y)
		from = from.min(Vector2(v.x, v.z))
		to = to.max(Vector2(v.x, v.z))
	var mid := (from + to) * 0.5
	for i in k.verts.size():
		k.verts[i] -= Vector3(mid.x, low, mid.y)


## Turned: [radius, height] from the foot up.
static func _round(k: MeshKit, rows: Array, col: Color, sides := 24, at := Vector3.ZERO) -> void:
	KitchenLooks.profile(k, at, rows.map(func(r: Array) -> Vector2: return Vector2(r[0], r[1])), col, 1.0, sides)


static func _eyes(k: MeshKit, at: Vector3, apart: float, r: float) -> void:
	for s: float in [-1.0, 1.0]:
		k.blob(at + Vector3(s * apart, 0, 0), Vector3(r * 0.85, r * 1.15, r * 0.6), DARK, 6, 10)
		k.blob(at + Vector3(s * apart - r * 0.25, r * 0.45, r * 0.5), Vector3.ONE * r * 0.28, Color("fff8ec"), 4, 6)


## Upright, on its point.
static func _top(k: MeshKit, c: Color, t: Color) -> void:
	_round(k, [[0.0, 0.0], [0.012, 0.004], [0.020, 0.024], [0.050, 0.052], [0.094, 0.088]], c)
	_round(k, [[0.094, 0.088], [0.112, 0.102], [0.118, 0.118], [0.113, 0.134], [0.096, 0.146]], t)
	_round(k, [[0.096, 0.146], [0.066, 0.158], [0.034, 0.166], [0.022, 0.180], [0.020, 0.214]], c)
	_round(k, [[0.020, 0.214], [0.030, 0.222], [0.032, 0.236], [0.024, 0.248], [0.0, 0.252]], t)
	for i in 3:                                     # dots, so one sees it turn
		var a := TAU * i / 3.0
		k.blob(Vector3(cos(a) * 0.070, 0.154, sin(a) * 0.070), Vector3(0.015, 0.008, 0.015), CREAM, 4, 9)


static func _pawn(k: MeshKit, c: Color, t: Color) -> void:
	_round(k, [[0.0, 0.0], [0.080, 0.0], [0.090, 0.012], [0.090, 0.030], [0.078, 0.042]], t)
	_round(k, [[0.078, 0.042], [0.070, 0.056], [0.050, 0.084], [0.038, 0.122], [0.035, 0.158]], c)
	_round(k, [[0.035, 0.158], [0.056, 0.164], [0.060, 0.174], [0.052, 0.184], [0.030, 0.188]], t)
	k.blob(Vector3(0, 0.238, 0), Vector3(0.066, 0.064, 0.066), c, 12, 22)
	_eyes(k, Vector3(0, 0.244, 0.060), 0.024, 0.011)


static func _eggcup(k: MeshKit, c: Color, t: Color) -> void:
	_round(k, [[0.0, 0.0], [0.062, 0.0], [0.072, 0.010], [0.068, 0.022], [0.040, 0.034], [0.024, 0.054], [0.026, 0.074]], c)
	_round(k, [[0.026, 0.074], [0.038, 0.078], [0.040, 0.086], [0.034, 0.092]], t)
	_round(k, [[0.034, 0.092], [0.062, 0.106], [0.078, 0.130], [0.082, 0.158], [0.080, 0.170], [0.071, 0.170], [0.066, 0.150]], c)
	k.blob(Vector3(0, 0.178, 0), Vector3(0.066, 0.086, 0.066), Color("fdf3e0"), 12, 20)
	_eyes(k, Vector3(0, 0.206, 0.059), 0.020, 0.008)


static func _bowl(k: MeshKit, c: Color, t: Color) -> void:
	_round(k, [[0.0, 0.0], [0.072, 0.0], [0.080, 0.010], [0.076, 0.022], [0.110, 0.040], [0.140, 0.072], [0.151, 0.098]], c, 30)
	_round(k, [[0.151, 0.098], [0.158, 0.106], [0.158, 0.116], [0.151, 0.124]], t, 30)
	_round(k, [[0.151, 0.124], [0.146, 0.132], [0.136, 0.130], [0.126, 0.092], [0.096, 0.056], [0.0, 0.044]], c.darkened(0.10), 30)
	for at: Array in [[-0.040, 0.030], [0.042, 0.018], [0.0, -0.046]]:       # three nuts
		k.blob(Vector3(at[0], 0.074, at[1]), Vector3(0.034, 0.032, 0.034), Color("b07a45"), 8, 12)
		k.blob(Vector3(at[0], 0.094, at[1]), Vector3(0.026, 0.016, 0.026), BARK, 6, 12)


const WICK := Vector3(0, 0.318, 0)

static func _holder(k: MeshKit, c: Color, t: Color) -> void:
	_round(k, [[0.0, 0.0], [0.092, 0.0], [0.110, 0.012], [0.116, 0.026], [0.108, 0.030], [0.092, 0.022], [0.040, 0.026]], c, 28)
	_round(k, [[0.040, 0.026], [0.026, 0.046], [0.024, 0.066]], c)
	_round(k, [[0.024, 0.066], [0.044, 0.078], [0.046, 0.092], [0.026, 0.104]], t)
	_round(k, [[0.026, 0.104], [0.022, 0.120], [0.046, 0.136], [0.054, 0.152], [0.052, 0.164], [0.040, 0.164]], c)
	k.hoop(Vector3(0.136, 0.050, 0), 0.034, 0.009, c, Basis(Vector3.RIGHT, PI * 0.5), 18, 7)
	_round(k, [[0.036, 0.150], [0.036, 0.284], [0.030, 0.294], [0.0, 0.290]], WAX, 18)
	k.blob(Vector3(0.034, 0.262, 0.010), Vector3(0.010, 0.026, 0.010), WAX, 6, 8)      # a drip
	k.rod(Vector3(0, 0.286, 0), WICK, 0.004, 0.003, 6, DARK)


static func flame() -> ArrayMesh:
	return cached("flame", func(k: MeshKit) -> void:
		_round(k, [[0.0, -0.006], [0.014, 0.004], [0.018, 0.018], [0.012, 0.038], [0.0, 0.062]], MeshKit.glow(Color("ffb648"), 0.85), 12)
		_round(k, [[0.0, -0.004], [0.008, 0.006], [0.009, 0.016], [0.0, 0.034]], MeshKit.glow(Color("fff3c4"), 0.95), 10, Vector3(0, 0, 0.011)))


static func _bell(k: MeshKit, c: Color, t: Color) -> void:
	k.blob(Vector3(0, 0.020, 0), Vector3.ONE * 0.022, t, 7, 12)
	_round(k, [[0.106, 0.016], [0.116, 0.008], [0.124, 0.014], [0.122, 0.030]], t, 30)
	_round(k, [[0.122, 0.030], [0.104, 0.052], [0.086, 0.088], [0.076, 0.124], [0.062, 0.150], [0.030, 0.166], [0.0, 0.168]], c, 30)
	_round(k, [[0.0, 0.140], [0.080, 0.088], [0.106, 0.016]], c.darkened(0.45), 30)
	k.hoop(Vector3(0, 0.112, 0), 0.0795, 0.005, t, Basis.IDENTITY, 30, 6)
	_round(k, [[0.0, 0.160], [0.022, 0.166], [0.018, 0.182], [0.024, 0.204], [0.030, 0.232], [0.026, 0.258], [0.014, 0.270], [0.0, 0.273]], BARK, 18)


# ------------------------------------------------------------------ cut out of a board

static func _ring(at: Vector2, r: Vector2, sides := 28, turn := 0.0) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in sides:
		out.append(at + (Vector2(cos(TAU * i / sides), sin(TAU * i / sides)) * r).rotated(turn))
	return out


static func _join(shapes: Array) -> PackedVector2Array:
	var all: PackedVector2Array = shapes[0]
	for s: PackedVector2Array in shapes.slice(1):
		var both := Geometry2D.merge_polygons(all, s)
		all = both[0]
		for one: PackedVector2Array in both:
			if one.size() > all.size():
				all = one
	return all


## A flat shape with soft edges, from `back` to `front`.
static func _plate(k: MeshKit, shape: PackedVector2Array, back: float, front: float, col: Color, soft := 0.008) -> void:
	if Geometry2D.is_polygon_clockwise(shape):
		shape.reverse()
	var n := shape.size()
	var inner := PackedVector2Array()
	for i in n:
		var a := shape[posmod(i - 1, n)]
		var b := shape[(i + 1) % n]
		var way := (b - a).normalized()
		inner.append(shape[i] + Vector2(-way.y, way.x) * soft)
	var loops := [[inner, back], [shape, back + soft], [shape, front - soft], [inner, front]]
	for l in 3:
		for i in n:
			var j := (i + 1) % n
			var a: PackedVector2Array = loops[l][0]
			var b: PackedVector2Array = loops[l + 1][0]
			var q := [Vector3(a[i].x, a[i].y, loops[l][1]), Vector3(a[j].x, a[j].y, loops[l][1]), Vector3(b[j].x, b[j].y, loops[l + 1][1]), Vector3(b[i].x, b[i].y, loops[l + 1][1])]
			k.tri(q[0], q[2], q[1], col.darkened(0.06))
			k.tri(q[0], q[3], q[2], col.darkened(0.06))
	var faces := Geometry2D.triangulate_polygon(inner)
	for i in range(0, faces.size(), 3):
		var p := [inner[faces[i]], inner[faces[i + 1]], inner[faces[i + 2]]]
		var c := Vector2((p[0] + p[1] + p[2]) / 3.0)
		k.tri_out(Vector3(p[0].x, p[0].y, front), Vector3(p[1].x, p[1].y, front), Vector3(p[2].x, p[2].y, front), col, Vector3(c.x, c.y, front - 1.0))
		k.tri_out(Vector3(p[0].x, p[0].y, back), Vector3(p[1].x, p[1].y, back), Vector3(p[2].x, p[2].y, back), col, Vector3(c.x, c.y, back + 1.0))


## Stands on a round runner. The lowest point is the middle of it, so it rocks about that.
const RUNNER := 0.26                # how round

static func _rocker(k: MeshKit, c: Color, t: Color) -> void:
	var runner := PackedVector2Array()
	for i in 17:
		var a := lerpf(-0.62, 0.62, i / 16.0)
		runner.append(Vector2(sin(a) * RUNNER, RUNNER - cos(a) * RUNNER))
	for i in 17:
		var a := lerpf(0.60, -0.60, i / 16.0)
		runner.append(Vector2(sin(a) * (RUNNER - 0.034), RUNNER - cos(a) * (RUNNER - 0.034)))
	for z: float in [-0.052, 0.052]:
		_plate(k, runner.duplicate(), z - 0.014, z + 0.014, t, 0.005)
	for x: float in [-0.075, 0.075]:
		k.rod(Vector3(x, 0.040, -0.058), Vector3(x, 0.040, 0.058), 0.012, 0.012, 10, t)
	var body := _join([_ring(Vector2(-0.010, 0.120), Vector2(0.118, 0.076)), _ring(Vector2(0.070, 0.222), Vector2(0.062, 0.060)), _ring(Vector2(0.050, 0.170), Vector2(0.048, 0.056)), _ring(Vector2(-0.116, 0.156), Vector2(0.040, 0.022), 20, -0.7)])
	_plate(k, body, -0.034, 0.034, c, 0.012)
	_plate(k, _ring(Vector2(0.140, 0.212), Vector2(0.036, 0.016), 18), -0.020, 0.020, Color("f0954a"), 0.006)
	for s: float in [-1.0, 1.0]:
		_plate(k, _ring(Vector2(-0.030, 0.128), Vector2(0.056, 0.034), 20, 0.25), s * 0.038 - 0.008, s * 0.038 + 0.008, t, 0.005)
		k.blob(Vector3(0.088, 0.236, s * 0.034), Vector3(0.010, 0.013, 0.006), DARK, 6, 10)


static func _fish(at: Vector2, s: float) -> PackedVector2Array:
	var tail := PackedVector2Array([at + Vector2(-0.046, 0.0) * s, at + Vector2(-0.104, 0.048) * s, at + Vector2(-0.112, 0.036) * s, at + Vector2(-0.090, 0.0) * s, at + Vector2(-0.112, -0.036) * s, at + Vector2(-0.104, -0.048) * s])
	return _join([_ring(at + Vector2(0.018, 0) * s, Vector2(0.082, 0.050) * s), tail])


static func _fishsign(k: MeshKit, c: Color, t: Color) -> void:
	# The flower colours the fish. The board stays wood.
	var wood := Color(BrassData.WOOD[1])
	var fish := c if c != wood else Color("a8713f")
	for x: float in [-0.095, 0.095]:
		Homely._soft(k, Vector3(x, 0.014, 0), Vector3(0.050, 0.028, 0.120), 0.011, t if c == wood else wood.darkened(0.2))
	var board := PackedVector2Array()
	for i in 40:
		var a := TAU * i / 40.0
		var d := Vector2(cos(a), sin(a))
		board.append(Vector2(0, 0.128) + Vector2(signf(d.x) * pow(absf(d.x), 0.45) * 0.176, signf(d.y) * pow(absf(d.y), 0.45) * 0.106))
	_plate(k, board, -0.020, 0.018, wood, 0.009)
	var rim := PackedVector2Array()
	for v: Vector2 in board:
		rim.append(Vector2(0, 0.128) + (v - Vector2(0, 0.128)) * Vector2(0.90, 0.84))
	_plate(k, rim, 0.0, 0.0195, wood.darkened(0.22), 0.001)
	_plate(k, _fish(Vector2(0.0, 0.140), 1.15), 0.010, 0.036, fish, 0.007)
	k.blob(Vector3(0.062, 0.152, 0.036), Vector3(0.010, 0.012, 0.005), DARK, 6, 10)
	for i in 3:                                     # water under it
		k.blob(Vector3(-0.072 + i * 0.072, 0.064, 0.020), Vector3(0.030, 0.008, 0.006), CREAM, 5, 12)


const LID := Vector3(0, 0.116, -0.078)       # the hinge

static func _box(k: MeshKit, c: Color, t: Color) -> void:
	Homely._soft(k, Vector3(0, 0.012, 0), Vector3(0.250, 0.024, 0.170), 0.010, t)
	for z: float in [-0.072, 0.072]:
		Homely._soft(k, Vector3(0, 0.064, z), Vector3(0.236, 0.104, 0.018), 0.007, c)
	for x: float in [-0.109, 0.109]:
		Homely._soft(k, Vector3(x, 0.064, 0), Vector3(0.018, 0.104, 0.154), 0.007, c.darkened(0.04))
	k.box(Vector3(0, 0.030, 0), Vector3(0.205, 0.012, 0.130), Color("b9546a"))
	k.blob(Vector3(0.024, 0.056, 0.008), Vector3(0.034, 0.024, 0.028), Color("b9b6bf"), 7, 12)       # the stone
	k.blob(Vector3(0.016, 0.070, 0.026), Vector3(0.006, 0.006, 0.004), DARK, 4, 7)
	k.blob(Vector3(0.036, 0.070, 0.025), Vector3(0.006, 0.006, 0.004), DARK, 4, 7)
	_heart(k, Vector3(0, 0.062, 0.080), 0.030, CORAL if t != Color(BrassData.WOOD[1]) else CREAM)


static func _heart(k: MeshKit, at: Vector3, r: float, col: Color) -> void:
	var mid := Vector2(at.x, at.y)
	var s := _join([_ring(mid + Vector2(-0.46, 0.34) * r, Vector2.ONE * r * 0.58, 18), _ring(mid + Vector2(0.46, 0.34) * r, Vector2.ONE * r * 0.58, 18),
		PackedVector2Array([mid + Vector2(-0.90, -0.02) * r, mid + Vector2(0.0, -1.0) * r, mid + Vector2(0.90, -0.02) * r, mid + Vector2(0.0, 0.5) * r])])
	_plate(k, s, at.z - 0.006, at.z + 0.006, col, 0.003)


## Hinged at the back, the origin is the hinge.
static func _lid(k: MeshKit, c: Color, t: Color) -> void:
	Homely._soft(k, Vector3(0, 0.014, 0.078), Vector3(0.254, 0.030, 0.178), 0.012, t)
	Homely._soft(k, Vector3(0, 0.032, 0.078), Vector3(0.212, 0.022, 0.136), 0.010, c)
	k.blob(Vector3(0, 0.016, 0.172), Vector3(0.014, 0.014, 0.012), Color(BrassData.BRASS[1]), 6, 10)


static func _number(k: MeshKit, c: Color, t: Color) -> void:
	Homely._soft(k, Vector3(0, 0.014, 0), Vector3(0.150, 0.028, 0.090), 0.011, t)
	_plate(k, _ring(Vector2(0, 0.156), Vector2(0.116, 0.142), 40), -0.018, 0.014, c.darkened(0.06), 0.008)
	_plate(k, _ring(Vector2(0, 0.156), Vector2(0.098, 0.122), 40), 0.0, 0.0155, t.darkened(0.30), 0.001)
	# A fat seven, its bar and its leg.
	var seven := _join([_ring(Vector2(-0.034, 0.214), Vector2(0.020, 0.020), 14), _ring(Vector2(0.036, 0.214), Vector2(0.021, 0.020), 14),
		PackedVector2Array([Vector2(-0.034, 0.194), Vector2(0.040, 0.194), Vector2(0.040, 0.234), Vector2(-0.034, 0.234)]),
		PackedVector2Array([Vector2(-0.032, 0.094), Vector2(0.008, 0.086), Vector2(0.057, 0.208), Vector2(0.016, 0.218)]), _ring(Vector2(-0.012, 0.091), Vector2(0.0205, 0.018), 14)])
	_plate(k, seven, 0.006, 0.034, c.lightened(0.14), 0.006)
	for y: float in [0.040, 0.272]:
		k.blob(Vector3(0, y, 0.014), Vector3(0.008, 0.008, 0.005), STEEL, 5, 9)


# ------------------------------------------------------------------ on the lathe

const SPIN := Vector3(0, 1.02, 0)          # the axle
const FOOT := -0.43                        # where the foot sits, at the chuck


## The piece that spins, along X from the chuck, cut as far as `line` says. It's made again for every bit, so it's
## put together by hand here and not with a MeshKit.
static func turned(model: String, line: Array, col: Color) -> ArrayMesh:
	var info: Dictionary = BrassData.THINGS[model]
	var long: float = info.long
	var thick: float = info.thick
	var cut := line.size()
	var at := cut / float(BrassWork.BITS)
	var rows: Array[Vector2] = []              # [along, radius]
	var paint: Array[Color] = []
	var bare := col.darkened(0.16)
	for i in BrassWork.BITS * 2 + 1:
		var along := i / float(BrassWork.BITS * 2)
		var fresh := cut > 0 and along <= at
		var r := BrassWork.want(model, along) + int(line[clampi(i / 2, 0, cut - 1)]) * 0.045 if fresh else 1.0
		rows.append(Vector2(along * long, maxf(r, 0.12) * thick))
		paint.append((col if fresh else bare).lightened(0.04 * sin(i * 1.3)))
	var sides := 22
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var faces := PackedInt32Array()
	for j in rows.size():
		var slope := rows[mini(j + 1, rows.size() - 1)] - rows[maxi(j - 1, 0)]
		var out := Vector2(-slope.y, slope.x).normalized()
		for i in sides:
			var a := TAU * i / sides
			verts.append(Vector3(rows[j].x, cos(a) * rows[j].y, sin(a) * rows[j].y))
			norms.append(Vector3(out.x, cos(a) * out.y, sin(a) * out.y))
			cols.append(paint[j].darkened(0.10) if i % 6 == 0 else paint[j])      # so one sees it turn
			if j > 0:
				var n := (i + 1) % sides
				var q := [(j - 1) * sides + i, (j - 1) * sides + n, j * sides + n, j * sides + i]
				faces.append_array([q[0], q[1], q[2], q[0], q[2], q[3]])
	for end: int in [0, rows.size() - 1]:            # both ends are flat
		var mid := verts.size()
		var way := Vector3.LEFT if end == 0 else Vector3.RIGHT
		for i in sides + 1:
			verts.append(Vector3(rows[end].x, 0, 0) if i == sides else verts[end * sides + i])
			norms.append(way)
			cols.append(paint[end].darkened(0.06))
		for i in sides:
			var n := (i + 1) % sides
			faces.append_array([mid + sides, mid + n, mid + i] if end == 0 else [mid + sides, mid + i, mid + n])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = norms
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = faces
	var mesh_ := ArrayMesh.new()
	mesh_.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh_


const DOTS := 34

static func dot() -> ArrayMesh:
	return cached("dot", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3(0.0072, 0.0072, 0.003), CREAM, 5, 10))


## The tip is the origin, the handle goes back along +Z and up a little.
static func chisel() -> ArrayMesh:
	return cached("chisel", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0, 0.006), Vector3(0, 0.030, 0.150), 0.007, 0.011, 10, STEEL)
		k.blob(Vector3(0, 0.001, 0.008), Vector3(0.015, 0.006, 0.016), STEEL.lightened(0.15), 5, 10)
		k.rod(Vector3(0, 0.030, 0.146), Vector3(0, 0.034, 0.166), 0.018, 0.018, 12, Color(BrassData.BRASS[1]))
		k.rod(Vector3(0, 0.034, 0.164), Vector3(0, 0.058, 0.280), 0.020, 0.026, 12, CORAL)
		k.blob(Vector3(0, 0.059, 0.284), Vector3.ONE * 0.026, CORAL, 7, 12))


## From the far end of the piece to the tailstock, one long.
static func quill() -> ArrayMesh:
	return cached("quill", func(k: MeshKit) -> void: k.rod(Vector3.ZERO, Vector3(1, 0, 0), 0.015, 0.020, 12, STEEL))


## What holds up the back of the board when it's tipped, one high.
static func legs() -> ArrayMesh:
	return cached("legs", func(k: MeshKit) -> void:
		for x: float in [-0.24, 0.24]:
			k.rod(Vector3(x, 0, -0.14), Vector3(x, 1, -0.14), 0.016, 0.016, 10, BARK))


## A curl of wood, or of brass.
static func curl(col: Color) -> ArrayMesh:
	return cached("curl " + col.to_html(false), func(k: MeshKit) -> void:
		for i in 9:
			var a := i * 0.62
			var b := (i + 1) * 0.62
			var ra := 0.020 - i * 0.0012
			var rb := 0.020 - (i + 1) * 0.0012
			for side in 2:
				var p := [Vector3(cos(a) * ra, sin(a) * ra, -0.008 + i * 0.0012), Vector3(cos(b) * rb, sin(b) * rb, -0.008 + i * 0.0012), Vector3(cos(b) * rb, sin(b) * rb, 0.008 + i * 0.0012), Vector3(cos(a) * ra, sin(a) * ra, 0.008 + i * 0.0012)]
				k.quad_out(p[0], p[1], p[2], p[3], col if side else col.darkened(0.15), Vector3.ZERO if side else Vector3(cos(a), sin(a), 0) * 0.1), 0.6)


# ------------------------------------------------------------------ on the router

const BED := Vector3(0, 0.862, 0)          # where the board lies
const THICK := 0.046


static func board(metal_: bool) -> ArrayMesh:
	return cached("board %s" % metal_, func(k: MeshKit) -> void:
		var c := Color(BrassData.BRASS[1] if metal_ else BrassData.WOOD[1])
		Homely._soft(k, Vector3(0, THICK * 0.5, 0), Vector3(BrassWork.PLANK.x + 0.14, THICK, BrassWork.PLANK.y + 0.04), 0.014, c)
		for i in 4 if not metal_ else 0:
			k.rod(Vector3(-0.35, THICK - 0.001, -0.15 + i * 0.10), Vector3(0.35, THICK - 0.001, -0.14 + i * 0.095), 0.0035, 0.0035, 5, c.darkened(0.16)))


## Stands at the end of the board: a fat foot, an arm over it. The screw is a part of its own.
static func clamp_body() -> ArrayMesh:
	return cached("clamp", func(k: MeshKit) -> void:
		Homely._soft(k, Vector3(0.075, 0.060, 0), Vector3(0.060, 0.170, 0.090), 0.024, TEAL)
		Homely._soft(k, Vector3(0.030, 0.140, 0), Vector3(0.150, 0.050, 0.080), 0.022, TEAL)
		k.rod(Vector3(0, 0.115, 0), Vector3(0, 0.168, 0), 0.026, 0.026, 14, Color(BrassData.BRASS[1])))


## The pad is at the origin.
static func clamp_screw() -> ArrayMesh:
	return cached("screw", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.018, 0), 0.034, 0.030, 16, CREAM)
		k.rod(Vector3(0, 0.016, 0), Vector3(0, 0.168, 0), 0.012, 0.012, 10, STEEL)
		k.rod(Vector3(-0.056, 0.164, 0), Vector3(0.056, 0.164, 0), 0.010, 0.010, 9, CORAL)
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * 0.058, 0.164, 0), Vector3.ONE * 0.017, CORAL, 6, 10))


## Looks along +Z. Straight up is snug.
static func dial() -> ArrayMesh:
	return cached("dial", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0, -0.012), Vector3(0, 0, 0), 0.082, 0.082, 30, BARK)
		k.rod(Vector3(0, 0, 0), Vector3(0, 0, 0.003), 0.074, 0.074, 30, CREAM)
		for i in 21:
			var v := i / 20.0
			var a := dial_turn(v)
			var col := [Color("d8c9a8"), HONEY, TEAL][BrassWork.grip(v)] as Color
			k.blob(Vector3(sin(a) * 0.056, cos(a) * 0.056, 0.004), Vector3(0.010, 0.010, 0.003) * (1.25 if BrassWork.grip(v) == 2 else 0.85), col, 4, 9)
		_plate(k, PackedVector2Array([Vector2(-0.011, 0.090), Vector2(0.011, 0.090), Vector2(0.0, 0.070)]), 0.002, 0.008, TEAL, 0.001))


static func dial_turn(v: float) -> float:
	return (v - BrassWork.SNUG) * 3.3


static func needle() -> ArrayMesh:
	return cached("needle", func(k: MeshKit) -> void:
		k.rod(Vector3(0, -0.012, 0.009), Vector3(0, 0.050, 0.009), 0.006, 0.003, 8, CORAL)
		k.blob(Vector3(0, 0, 0.009), Vector3(0.012, 0.012, 0.006), CORAL, 5, 11))


## A lump of dust, one for every patch of the board.
static func lump(col: Color) -> ArrayMesh:
	return cached("lump " + col.to_html(false), func(k: MeshKit) -> void:
		k.blob(Vector3.ZERO, Vector3(0.056, 0.034, 0.056), col, 6, 12)
		k.blob(Vector3(0.026, 0.010, 0.014), Vector3(0.030, 0.026, 0.030), col.lightened(0.06), 5, 9)
		k.blob(Vector3(-0.022, 0.012, -0.016), Vector3(0.026, 0.024, 0.028), col.darkened(0.05), 5, 9))


static func dust_color(model: String) -> Color:
	return Color(BrassData.BRASS[1]).lightened(0.25) if BrassData.metal(model) else Color("efd3a2")


## A hand brush, its hairs at the origin.
static func brush() -> ArrayMesh:
	return cached("brush", func(k: MeshKit) -> void:
		for i in 9:
			for j in 3:
				k.rod(Vector3((i - 4) * 0.016 * 1.12, 0.0, (j - 1) * 0.016), Vector3((i - 4) * 0.016, 0.052, (j - 1) * 0.013), 0.009, 0.007, 6, CREAM if (i + j) % 2 else CREAM.darkened(0.07))
		Homely._soft(k, Vector3(0, 0.066, 0), Vector3(0.168, 0.036, 0.062), 0.016, CORAL)
		Homely._path(k, [Vector3(0, 0.078, 0.020), Vector3(0, 0.104, 0.070), Vector3(0, 0.112, 0.150)], 0.017, HONEY)
		k.blob(Vector3(0, 0.112, 0.156), Vector3.ONE * 0.020, HONEY, 6, 11))
