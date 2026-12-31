class_name PrinterLooks
extends RefCounted
## The three printers: one of driftwood and string that never stands quite still, a round tidy one, and a big one
## in a glass house with two spools. They share their middle, so whatever is on the bed stays where it is.

const CX := -0.10                    # the middle of the bed, the bucket hangs to the right of it
const BED := 0.62                    # its top
const TOP := 0.485                   # of the table underneath
const BACK := -0.10                  # where the beam runs
const HALF := {1: 0.20, 2: 0.25, 3: 0.33}       # half a bed
const WIDE := {1: 0.37, 2: 0.42, 3: 0.46}       # half the table
const POSTS := {1: 1.24, 2: 1.32, 3: 1.36}
const KNOB := Vector3(CX, 0.392, 0.476)
const TILT := -0.62
const BUCKET_R := 0.105

const DRIFT := Color("cdb18a")
const DRIFT_DARK := Color("9a7b5c")
const STRING := Color("e9dcb6")
const SHELL := Color("f2b9a4")
const CREAM := Color("f6ead0")
const TEAL := Color("5fb0a8")
const PLUM := Color("6d5a8e")
const GOLD := Color("e9b660")
const SLATE := Color("4b5566")
const INK := Color("382c35")

static var _made := {}


static func build(k: MeshKit, kind: String) -> bool:
	if kind == PrintData.PRINTER:
		_body(k, 1)
		for part: Array in [[bed(1), Vector3(CX, BED, 0)], [beam(1), Vector3(CX, BED + 0.34, BACK)], [head(1), Vector3(CX + 0.06, BED + 0.24, 0)], [knob(1), KNOB], [bucket(1), bucket_at(1)], [spool(PrintData.color("poppy")), spool_at(1, 0)]]:
			var a := (part[0] as ArrayMesh).surface_get_arrays(0)
			var turn := knob_turn(0.4) if part[1] == KNOB else Basis.IDENTITY
			k.verts.append_array(Transform3D(turn, part[1]) * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array))
			k.norms.append_array(Transform3D(turn, Vector3.ZERO) * (a[Mesh.ARRAY_NORMAL] as PackedVector3Array))
			k.cols.append_array(a[Mesh.ARRAY_COLOR])
		return true
	return false


static func _part(key: String, fill: Callable, most := 0.92) -> ArrayMesh:
	if not _made.has(key):
		var k := MeshKit.new()
		fill.call(k)
		k.soften(most)
		_made[key] = k.commit()
	return _made[key]


static func bucket_at(lvl: int) -> Vector3:
	return Vector3(CX + float(WIDE[lvl]) + 0.155, 0.275, 0.12)


static func spool_at(lvl: int, i: int) -> Vector3:
	match lvl:
		1: return Vector3(CX - 0.17, 1.335, BACK)
		2: return Vector3(CX - 0.02, 1.445, BACK)
	return Vector3(CX - 0.16 + 0.32 * i, 1.515, -0.06)


static func bulb_at(lvl: int) -> Vector3:
	return [Vector3.ZERO, Vector3(CX + 0.13, 1.235, BACK), Vector3(CX + 0.15, 1.352, BACK), Vector3(CX + 0.33, 1.425, 0.22)][lvl]


static func knob_turn(value: float) -> Basis:
	return Basis(Vector3.RIGHT, TILT) * Basis(Vector3.BACK, -value * 2.3)


# ------------------------------------------------------------------ what stands still

static func body(lvl: int) -> ArrayMesh:
	return _part("body %d" % lvl, _body.bind(lvl))


static func _body(k: MeshKit, lvl: int) -> void:
	match lvl:
		1: _driftwood(k)
		2: _tidy(k)
		3: _grand(k)


static func _eyes(k: MeshKit, apart: float, r: float) -> void:
	var turn := Basis(Vector3.RIGHT, TILT)
	for s: float in [-1.0, 1.0]:
		var at := KNOB + turn * Vector3(s * apart, 0.040, -0.004)
		k.blob(at, Vector3(r, r * 1.2, r * 0.7), INK, 6, 10)
		k.blob(at + turn * Vector3(-r * 0.25, r * 0.45, r * 0.58), Vector3.ONE * r * 0.30, Color("fffaf0"), 4, 7)


static func _crooked(k: MeshKit, points: Array, r: float, col: Color) -> void:
	for i in points.size() - 1:
		k.rod(points[i], points[i + 1], r * (1.0 - 0.07 * i), r * (1.0 - 0.07 * (i + 1)), 9, col)
		if i > 0:
			k.blob(points[i], Vector3.ONE * r * (1.03 - 0.07 * i), col, 5, 9)


static func _wrap(k: MeshKit, at: Vector3, r: float, axis: Vector3) -> void:
	var turn := Basis(Quaternion(Vector3.UP, axis.normalized()))
	for i in 4:
		k.hoop(at + turn * Vector3(0, (i - 1.5) * 0.017, 0), r, 0.010, STRING if i % 2 else STRING.darkened(0.08), turn * Basis(Vector3.RIGHT, 0.12 * (1 if i % 2 else -1)), 12, 5)


static func _driftwood(k: MeshKit) -> void:
	for leg: Array in [[-0.29, 0.25, -0.03], [0.27, 0.27, 0.04], [0.30, -0.27, 0.02], [-0.27, -0.26, -0.05]]:
		_crooked(k, [Vector3(CX + leg[0] * 1.08, 0.02, leg[1] * 1.06), Vector3(CX + leg[0] + leg[2], 0.22, leg[1]), Vector3(CX + leg[0] * 0.92, 0.42, leg[1])], 0.052, DRIFT_DARK)
		k.blob(Vector3(CX + leg[0] * 1.08, 0.03, leg[1] * 1.06), Vector3(0.064, 0.034, 0.064), DRIFT_DARK.darkened(0.1), 5, 9)
	# Three boards that never belonged together.
	for i in 3:
		Homely._soft(k, Vector3(CX + 0.006 * (i - 1), TOP - 0.040 - 0.006 * (i % 2), (i - 1) * 0.262), Vector3(0.74 + 0.03 * (i % 2), 0.080, 0.250), 0.026, [DRIFT, DRIFT.lightened(0.10), DRIFT.darkened(0.06)][i], Basis(Vector3.UP, 0.035 * (i - 1)) * Basis(Vector3.BACK, 0.012 * (1 - i)))
	for x: float in [-0.10, 0.10]:
		k.rod(Vector3(CX + x, 0.523, -0.37), Vector3(CX + x * 1.05, 0.523, 0.36), 0.019, 0.017, 8, DRIFT_DARK)
		for z: float in [-0.33, 0.32]:
			k.blob(Vector3(CX + x, 0.496, z), Vector3(0.036, 0.024, 0.036), STRING, 4, 8)
	# Two posts and a branch, held by string.
	_crooked(k, [Vector3(CX - 0.285, 0.42, BACK), Vector3(CX - 0.315, 0.74, BACK - 0.012), Vector3(CX - 0.275, 1.02, BACK + 0.010), Vector3(CX - 0.300, 1.27, BACK)], 0.042, DRIFT)
	_crooked(k, [Vector3(CX + 0.285, 0.42, BACK), Vector3(CX + 0.270, 0.70, BACK + 0.012), Vector3(CX + 0.312, 1.00, BACK - 0.010), Vector3(CX + 0.280, 1.22, BACK)], 0.042, DRIFT)
	_crooked(k, [Vector3(CX - 0.40, 1.225, BACK), Vector3(CX - 0.05, 1.250, BACK), Vector3(CX + 0.38, 1.190, BACK)], 0.036, DRIFT.lightened(0.06))
	_wrap(k, Vector3(CX - 0.298, 1.232, BACK), 0.052, Vector3.UP)
	_wrap(k, Vector3(CX + 0.284, 1.203, BACK), 0.050, Vector3.UP)
	_wrap(k, Vector3(CX - 0.288, 0.51, BACK), 0.050, Vector3.UP)
	_wrap(k, Vector3(CX + 0.280, 0.51, BACK), 0.050, Vector3.UP)
	# One twig is still alive.
	k.rod(Vector3(CX + 0.31, 1.20, BACK), Vector3(CX + 0.36, 1.31, BACK + 0.01), 0.012, 0.008, 6, DRIFT_DARK)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(CX + 0.36 + s * 0.030, 1.332 + 0.010 * s, BACK + 0.01), Vector3(0.036, 0.014, 0.020), Color("8fc061"), 5, 8)
	k.rod(Vector3(CX - 0.17, 1.235, BACK), Vector3(CX - 0.17, 1.335, BACK), 0.016, 0.014, 7, DRIFT_DARK)
	k.rod(Vector3(CX - 0.235, 1.335, BACK), Vector3(CX - 0.105, 1.335, BACK), 0.014, 0.014, 8, DRIFT_DARK)
	# The face.
	Homely._soft(k, KNOB + Basis(Vector3.RIGHT, TILT) * Vector3(0, 0, -0.045), Vector3(0.46, 0.175, 0.080), 0.036, SHELL, Basis(Vector3.RIGHT, TILT) * Basis(Vector3.BACK, 0.03))
	_eyes(k, 0.155, 0.024)
	_arm(k, 1, DRIFT_DARK)


## What the bucket hangs on.
static func _arm(k: MeshKit, lvl: int, col: Color) -> void:
	var at := bucket_at(lvl)
	k.rod(Vector3(CX + float(WIDE[lvl]) - 0.05, 0.425, at.z), Vector3(at.x + 0.02, 0.445, at.z), 0.017, 0.014, 8, col)
	k.blob(Vector3(at.x + 0.025, 0.452, at.z), Vector3.ONE * 0.021, col, 5, 8)


static func _tidy(k: MeshKit) -> void:
	Homely._soft(k, Vector3(CX, 0.245, 0), Vector3(0.80, 0.37, 0.74), 0.10, TEAL)
	Homely._soft(k, Vector3(CX, 0.448, 0), Vector3(0.84, 0.074, 0.78), 0.036, CREAM)
	for x: float in [-0.29, 0.29]:
		for z: float in [-0.26, 0.26]:
			k.blob(Vector3(CX + x, 0.040, z), Vector3(0.070, 0.044, 0.070), CREAM.darkened(0.12), 6, 12)
	for x: float in [-0.12, 0.12]:
		k.rod(Vector3(CX + x, 0.523, -0.36), Vector3(CX + x, 0.523, 0.34), 0.017, 0.017, 10, GOLD)
		for z: float in [-0.34, 0.33]:
			k.blob(Vector3(CX + x, 0.502, z), Vector3(0.034, 0.030, 0.034), CREAM.darkened(0.06), 5, 10)
	# One round arch.
	var arch: Array[Vector3] = [Vector3(CX - 0.345, 0.46, BACK)]
	for i in 9:
		var a := PI - PI * 0.5 * i / 8.0
		arch.append(Vector3(CX - 0.205 + cos(a) * 0.14, 1.18 + sin(a) * 0.14, BACK))
	for i in 9:
		var a := PI * 0.5 - PI * 0.5 * i / 8.0
		arch.append(Vector3(CX + 0.205 + cos(a) * 0.14, 1.18 + sin(a) * 0.14, BACK))
	arch.append(Vector3(CX + 0.345, 0.46, BACK))
	PrintLooks.thread(k, arch, 0.040, CREAM, 12)
	for x: float in [-1.0, 1.0]:
		k.blob(Vector3(CX + x * 0.345, 0.50, BACK), Vector3(0.062, 0.040, 0.062), GOLD, 6, 12)
		k.blob(Vector3(CX + x * 0.255, 1.335, BACK), Vector3(0.050, 0.046, 0.034), TEAL, 6, 12)
	k.rod(Vector3(CX - 0.02, 1.33, BACK), Vector3(CX - 0.02, 1.445, BACK), 0.018, 0.016, 9, GOLD)
	k.rod(Vector3(CX - 0.09, 1.445, BACK), Vector3(CX + 0.05, 1.445, BACK), 0.014, 0.014, 9, GOLD)
	Homely._soft(k, KNOB + Basis(Vector3.RIGHT, TILT) * Vector3(0, 0, -0.045), Vector3(0.50, 0.180, 0.085), 0.040, CREAM.lightened(0.02), Basis(Vector3.RIGHT, TILT))
	_eyes(k, 0.165, 0.025)
	_arm(k, 2, GOLD)


static func _grand(k: MeshKit) -> void:
	Homely._soft(k, Vector3(CX, 0.250, 0), Vector3(0.90, 0.38, 0.84), 0.08, PLUM)
	Homely._soft(k, Vector3(CX, 0.450, 0), Vector3(0.94, 0.070, 0.85), 0.034, CREAM)
	Homely._soft(k, Vector3(CX, 0.100, 0), Vector3(0.94, 0.050, 0.88), 0.024, GOLD)
	for x: float in [-0.34, 0.34]:
		for z: float in [-0.31, 0.31]:
			k.blob(Vector3(CX + x, 0.036, z), Vector3(0.074, 0.040, 0.074), PLUM.darkened(0.2), 6, 12)
	for x: float in [-0.425, 0.425]:
		for z: float in [-0.390, 0.390]:
			k.rod(Vector3(CX + x, 0.46, z), Vector3(CX + x, 1.375, z), 0.024, 0.024, 10, GOLD)
			k.blob(Vector3(CX + x, 0.492, z), Vector3(0.038, 0.024, 0.038), GOLD.darkened(0.08), 5, 10)
	Homely._soft(k, Vector3(CX, 1.392, 0), Vector3(0.94, 0.070, 0.88), 0.034, CREAM)
	Homely._soft(k, Vector3(CX, 1.442, -0.02), Vector3(0.66, 0.050, 0.58), 0.024, PLUM)
	Homely._soft(k, Vector3(CX, 1.346, 0.32), Vector3(0.56, 0.020, 0.050), 0.009, MeshKit.glow(Color("ffe9bd"), 0.7))
	for x: float in [-0.20, 0.20]:
		k.rod(Vector3(CX + x, 0.523, -0.36), Vector3(CX + x, 0.523, 0.36), 0.018, 0.018, 10, GOLD)
	for s: float in [-1.0, 1.0]:
		for e: float in [-0.075, 0.075]:
			k.rod(Vector3(CX + s * 0.16 + e, 1.455, -0.06), Vector3(CX + s * 0.16 + e, 1.520, -0.06), 0.012, 0.012, 7, GOLD)
		k.rod(Vector3(CX + s * 0.16 - 0.085, 1.515, -0.06), Vector3(CX + s * 0.16 + 0.085, 1.515, -0.06), 0.012, 0.012, 9, GOLD.darkened(0.1))
	Homely._soft(k, KNOB + Basis(Vector3.RIGHT, TILT) * Vector3(0, 0, -0.030), Vector3(0.54, 0.180, 0.085), 0.040, CREAM.lightened(0.02), Basis(Vector3.RIGHT, TILT))
	_eyes(k, 0.175, 0.026)
	_arm(k, 3, GOLD)


## The glass of the big one: both sides and the back. The front is open.
static func panes() -> ArrayMesh:
	return _part("panes", func(k: MeshKit) -> void:
		var c := Color("cfeeee")
		for x: float in [-0.425, 0.425]:
			k.box(Vector3(CX + x, 0.925, 0), Vector3(0.010, 0.86, 0.73), c)
		k.box(Vector3(CX, 0.925, -0.390), Vector3(0.80, 0.86, 0.010), c))


# ------------------------------------------------------------------ what moves

static func bed(lvl: int) -> ArrayMesh:
	return _part("bed %d" % lvl, func(k: MeshKit) -> void:
		var w: float = float(HALF[lvl]) * 2.0
		var rim: Color = [DRIFT_DARK, DRIFT_DARK, GOLD, GOLD][lvl]
		Homely._soft(k, Vector3(0, -0.012, 0), Vector3(w, 0.024, w * (1.0 if lvl < 3 else 0.94)), 0.010, SLATE)
		Homely._soft(k, Vector3(0, -0.040, 0), Vector3(w + 0.020, 0.034, w * (1.0 if lvl < 3 else 0.94) + 0.020), 0.014, rim)
		for x: float in [-0.10, 0.10]:
			k.blob(Vector3(x * (1.0 if lvl == 1 else (1.2 if lvl == 2 else 2.0)), -0.068, 0), Vector3(0.036, 0.026, 0.060), rim.darkened(0.15), 5, 9))


## The bar the head runs along. Its origin is the middle of the bar.
static func beam(lvl: int) -> ArrayMesh:
	return _part("beam %d" % lvl, func(k: MeshKit) -> void:
		var half: float = [0.0, 0.33, 0.375, 0.41][lvl]
		var col: Color = [DRIFT, DRIFT.lightened(0.12), GOLD, GOLD][lvl]
		k.rod(Vector3(-half, 0, 0), Vector3(half, 0, 0), 0.017, 0.017, 10, col)
		for s: float in [-1.0, 1.0]:
			if lvl == 1:
				_wrap(k, Vector3(s * 0.292, 0, 0), 0.050, Vector3.UP)
			elif lvl == 2:
				Homely._soft(k, Vector3(s * 0.345, 0, 0), Vector3(0.110, 0.090, 0.110), 0.036, TEAL)
			else:
				Homely._soft(k, Vector3(s * 0.385, 0, 0), Vector3(0.050, 0.070, 0.080), 0.022, PLUM))


## The head, with the tip of its nozzle at the origin.
static func head(lvl: int) -> ArrayMesh:
	return _part("head %d" % lvl, func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.002, 0), Vector3(0, 0.034, 0), 0.0065, 0.022, 10, Color("e6a94f"))
		var col: Color = [SHELL, SHELL, TEAL, PLUM][lvl]
		if lvl == 1:
			k.blob(Vector3(0, 0.082, -0.030), Vector3(0.056, 0.054, 0.066), Color("a97b52"), 7, 12)
			k.hoop(Vector3(0, 0.082, -0.030), 0.057, 0.008, STRING, Basis(Vector3.BACK, PI * 0.5) * Basis(Vector3.UP, 0.0), 14, 5)
		else:
			Homely._soft(k, Vector3(0, 0.080, -0.034), Vector3(0.110, 0.094, 0.130), 0.034, col)
			k.blob(Vector3(0, 0.080, 0.034), Vector3(0.026, 0.026, 0.010), CREAM, 6, 12))


static func knob(lvl: int) -> ArrayMesh:
	return _part("knob %d" % lvl, func(k: MeshKit) -> void:
		var col: Color = [DRIFT, Color("e2745f"), Color("ee9a54"), GOLD][lvl]
		k.rod(Vector3(0, 0, -0.012), Vector3(0, 0, 0.024), 0.056, 0.053, 18, col)
		k.rod(Vector3(0, 0, 0.024), Vector3(0, 0, 0.034), 0.053, 0.040, 18, col.lightened(0.10))
		for i in 9:
			var a := TAU * i / 9.0
			k.blob(Vector3(cos(a) * 0.054, sin(a) * 0.054, 0.006), Vector3(0.012, 0.012, 0.018), col.darkened(0.06), 4, 7)
		k.box(Vector3(0, 0.026, 0.036), Vector3(0.011, 0.034, 0.009), CREAM))


static func bucket(lvl: int) -> ArrayMesh:
	return _part("bucket %d" % lvl, func(k: MeshKit) -> void:
		var col: Color = [DRIFT, Color("9fc3cf"), CREAM, CREAM][lvl]
		var rim: Color = [STRING, STRING, TEAL, GOLD][lvl]
		var sides := 18
		var low := 0.076
		var high := 0.150
		var inner := col.darkened(0.24)
		for i in sides:
			var a := Vector3(cos(TAU * i / sides), 0, sin(TAU * i / sides))
			var b := Vector3(cos(TAU * (i + 1) / sides), 0, sin(TAU * (i + 1) / sides))
			var up := Vector3.UP * high
			k.quad_out(a * low, b * low, b * BUCKET_R + up, a * BUCKET_R + up, col, Vector3.UP * 0.07)
			# The inside looks at the middle.
			var ia := a * (low - 0.008) + Vector3.UP * 0.010
			var ib := b * (low - 0.008) + Vector3.UP * 0.010
			k.quad_out(ia, ib, b * (BUCKET_R - 0.008) + up, a * (BUCKET_R - 0.008) + up, inner, (a + b) * 0.5 + Vector3.UP * 0.07)
			k.tri_out(Vector3.UP * 0.010, ia, ib, inner, Vector3.DOWN)
			k.tri_out(Vector3.ZERO, a * low, b * low, col.darkened(0.1), Vector3.UP)
		k.hoop(Vector3.UP * high, BUCKET_R - 0.002, 0.009, rim, Basis.IDENTITY, 20, 6)
		k.hoop(Vector3.UP * 0.052, 0.090, 0.006, rim, Basis.IDENTITY, 20, 5)
		for i in 10:                                    # the handle, up to the arm
			var a := PI * i / 10.0
			var b := PI * (i + 1) / 10.0
			k.rod(Vector3(cos(a) * BUCKET_R, high + sin(a) * 0.030, 0), Vector3(cos(b) * BUCKET_R, high + sin(b) * 0.030, 0), 0.006, 0.006, 6, INK.lightened(0.25), false))


## Where the i-th little squirt lies in it.
static func heap(i: int) -> Vector3:
	if i < 4:
		return Vector3(cos(i * 1.571 + 0.4) * 0.040, 0.014, sin(i * 1.571 + 0.4) * 0.040)
	if i < 8:
		return Vector3(cos(i * 1.571 + 1.2) * 0.046, 0.066, sin(i * 1.571 + 1.2) * 0.046)
	return Vector3(0.026 * (1 if i % 2 else -1), 0.118, 0.012 * (1 if i % 2 else -1))


static func spool(c: Color) -> ArrayMesh:
	return _part("spool " + c.to_html(false), func(k: MeshKit) -> void:
		for s: float in [-1.0, 1.0]:
			k.rod(Vector3(s * 0.034, 0, 0), Vector3(s * 0.045, 0, 0), 0.086, 0.086, 20, Color("d9b483"))
		for i in 4:
			k.hoop(Vector3((i - 1.5) * 0.017, 0, 0), 0.056, 0.012, c.darkened(0.06 * (i % 2)), Basis(Vector3.BACK, PI * 0.5), 18, 6)
		k.rod(Vector3(-0.034, 0, 0), Vector3(0.034, 0, 0), 0.050, 0.050, 16, c.darkened(0.12), false))


## Everything there is to see of them and of what they print, for the tests that look at shapes.
static func shapes() -> Dictionary:
	var out := {"panes": panes(), "spool": spool(GOLD), "squirt": PrintLooks.squirt(GOLD), "noodles": PrintLooks.noodles(2, GOLD)}
	for lvl in [1, 2, 3]:
		for part: Array in [["body", body(lvl)], ["bed", bed(lvl)], ["beam", beam(lvl)], ["head", head(lvl)], ["knob", knob(lvl)], ["bucket", bucket(lvl)]]:
			out["printer %d %s" % [lvl, part[0]]] = part[1]
	for model: String in PrintData.MODELS:
		out["printed " + model] = PrintLooks.painted(model, ["poppy", "daisy"])
	return out


# ------------------------------------------------------------------ putting it together

static func furnish(base: Base, p: Base.Piece, root: Node3D, block: StaticBody3D) -> void:
	var lvl := PrintWork.level(p)
	var w: float = WIDE[lvl]
	base._block(block, Vector3(CX, 0.30, 0.02), Vector3(w * 2.0, 0.60, 0.86))
	if lvl == 3:
		base._block(block, Vector3(CX, 1.0, -0.02), Vector3(w * 2.0, 0.80, 0.80))
	else:
		base._block(block, Vector3(CX, 0.98, BACK), Vector3(w * 1.9, 0.76, 0.24))
	base._block(block, bucket_at(lvl) + Vector3(0, 0.08, 0), Vector3(0.22, 0.34, 0.24))
	var shake := Node3D.new()                       # all of it wobbles together
	root.add_child(shake)
	p.parts["shake"] = shake
	p.parts["level"] = lvl
	base._mesh(shake, body(lvl))
	if lvl == 3:
		var glass := base._mesh(shake, panes(), base._glass)
		glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for part: Array in [["bed", bed(lvl), Vector3(CX, BED, 0)], ["beam", beam(lvl), Vector3(CX, BED + 0.34, BACK)], ["head", head(lvl), Vector3(CX, BED + 0.24, 0)], ["knob", knob(lvl), KNOB], ["bucket", bucket(lvl), bucket_at(lvl)]]:
		p.parts[part[0]] = base._mesh(shake, part[1])
		p.parts[part[0]].position = part[2]
	p.parts.knob.basis = knob_turn(0.0)
	var spools: Array = []
	for i in (2 if lvl == 3 else 1):
		spools.append(base._mesh(shake, spool(PrintData.color(PrintData.PLAIN))))
		spools[i].position = spool_at(lvl, i)
		spools[i].set_meta("keep_color", true)
	p.parts["spools"] = spools
	# The same little bulb other machines wear: it's there on a grid, and lit while there are sparks.
	PowerLooks.setup()
	var bulb := base._mesh(shake, PowerLooks._bulb_mesh(), PowerLooks._parts)
	bulb.position = bulb_at(lvl)
	bulb.scale = Vector3.ONE * 0.62
	bulb.set_instance_shader_parameter("spark_motion", Vector4(0, 0, 0, 6))
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.visible = false
	p.parts["spark_bulb"] = bulb
