class_name GrandLooks
## The big furniture: how it looks, what's solid about it, where you sit on it and where it hangs.

const MILK := Color("f4e6cd")
const OAK := Color("a5684c")
const HONEY := Color("d09a62")
const BRASS := Color("e2b15c")
const DARK := Color("5e3b38")
const PLUM := Color("a35d78")
const ROSE := Color("d796a4")
const CREAM := Color("fbeecf")
const TEAL := Color("4c8d8b")
const FACE := Vector3(0, 1.80, 0.232)
const LAMP := Color("ffd693")

## Where somebody sits: [place from the middle of the piece, which way they face, 0 is out of its front].
## Two that belong together are side by side, so they can lean on each other.
const SEATS := {
	GrandData.SOFA: [[Vector3(1.15, 0, -1.14), 0.0], [Vector3(-0.02, 0, -1.14), 0.0], [Vector3(-1.14, 0, -0.02), PI * 0.5], [Vector3(-1.14, 0, 1.15), PI * 0.5]],
	FairData.WHEEL: [[Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0],
		[Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0], [Vector3.ZERO, 0.0]],      # two in each acorn, where they are is FairWheel.seat
}
const BENCH := -1.02               # the middle of the piano's bench
const KEYS := Vector3(0, 0.765, -0.50)

static var _made := {}


static func _once(key: String, build: Callable) -> ArrayMesh:
	if not _made.has(key):
		var k := MeshKit.new()
		build.call(k)
		k.soften()
		_made[key] = k.commit()
	return _made[key]


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		GrandData.SOFA: _sofa(k)
		GrandData.PIANO:
			_piano(k)
		GrandData.CLOCK:
			_clock(k)
			Homely._clock_hand(k, FACE + Vector3.BACK * 0.02, 0.15, 0.024, -0.8)
			Homely._clock_hand(k, FACE + Vector3.BACK * 0.03, 0.22, 0.016, 0.79)
			_bob(k, 0.0)
		GrandData.RUG: _rug(k)
		GrandData.CHANDELIER:
			_chandelier(k)
			_drops(k)
			_flames(k)
		GrandData.TOWER: TowerLooks.small(k)
		_: return false
	return true


# ------------------------------------------------------------------ the corner sofa

static func _sofa(k: MeshKit) -> void:
	var low := PLUM.darkened(0.2)
	for at: Vector2 in [Vector2(-1.6, -1.6), Vector2(1.6, -1.6), Vector2(1.6, -0.82), Vector2(-1.6, 1.6), Vector2(-0.82, 1.6), Vector2(-0.82, -0.82)]:
		k.rod(Vector3(at.x, 0, at.y), Vector3(at.x, 0.2, at.y), 0.062, 0.088, 10, DARK)
	# The frame: one long side and one from its corner to the front.
	Homely._soft(k, Vector3(0, 0.276, -1.23), Vector3(3.42, 0.285, 0.98), 0.13, low)
	Homely._soft(k, Vector3(-1.23, 0.276, 0.44), Vector3(0.98, 0.285, 2.54), 0.13, low)
	# Backs: plump hills, two and two, and a round one in the corner.
	for x: float in [-0.02, 1.13]:
		Homely._cushion(k, Vector3(x, 0.70, -1.56), Vector3(1.22, 0.88, 0.34), PLUM)
		Homely._cushion(k, Vector3(x, 0.431, -1.10), Vector3(1.13, 0.19, 0.84), ROSE)
		Homely._cushion(k, Vector3(x, 0.77, -1.42), Vector3(1.08, 0.58, 0.25), ROSE.lightened(0.06), Basis(Vector3.RIGHT, -0.095))
	for z: float in [-0.02, 1.13]:
		Homely._cushion(k, Vector3(-1.56, 0.70, z), Vector3(0.34, 0.88, 1.22), PLUM)
		Homely._cushion(k, Vector3(-1.10, 0.431, z), Vector3(0.84, 0.19, 1.13), ROSE)
		Homely._cushion(k, Vector3(-1.42, 0.77, z), Vector3(0.25, 0.58, 1.08), ROSE.lightened(0.06), Basis(Vector3.BACK, 0.095))
	Homely._cushion(k, Vector3(-1.42, 0.71, -1.42), Vector3(0.62, 0.92, 0.62), PLUM)
	Homely._cushion(k, Vector3(-1.12, 0.431, -1.12), Vector3(1.06, 0.188, 1.06), ROSE)
	# Arms at both ends.
	Homely._cushion(k, Vector3(1.64, 0.52, -1.16), Vector3(0.27, 0.52, 1.0), PLUM)
	k.blob(Vector3(1.645, 0.71, -1.15), Vector3(0.135, 0.105, 0.48), PLUM.lightened(0.1), 9, 16)
	Homely._cushion(k, Vector3(-1.16, 0.52, 1.64), Vector3(1.0, 0.52, 0.27), PLUM)
	k.blob(Vector3(-1.15, 0.71, 1.645), Vector3(0.48, 0.105, 0.135), PLUM.lightened(0.1), 9, 16)
	# Loose cushions where nobody sits.
	Homely._cushion(k, Vector3(-0.98, 0.72, -0.99), Vector3(0.44, 0.44, 0.19), CREAM, Basis(Vector3.UP, PI * 0.25) * Basis(Vector3.RIGHT, -0.24))
	k.blob(Vector3(-0.91, 0.735, -0.92), Vector3(0.035, 0.035, 0.035), BRASS, 5, 8)
	Homely._cushion(k, Vector3(-1.15, 0.70, -0.82), Vector3(0.17, 0.36, 0.36), TEAL, Basis(Vector3.RIGHT, 0.3) * Basis(Vector3.BACK, 0.3))


# ------------------------------------------------------------------ the piano

## The line round a grand piano seen from above, keys at -Z. Long straight side on +X: the low strings.
static func _outline(grow := 0.0) -> PackedVector2Array:
	var points: Array[Vector2] = [Vector2(0.80, -0.34), Vector2(0.81, 0.35), Vector2(0.79, 0.95), Vector2(0.60, 1.24), Vector2(0.28, 1.27), Vector2(0.03, 1.08), Vector2(-0.13, 0.76),
		Vector2(-0.38, 0.52), Vector2(-0.68, 0.38), Vector2(-0.81, 0.14), Vector2(-0.80, -0.34)]
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var a := points[maxi(i - 1, 0)]
		var d := points[mini(i + 2, points.size() - 1)]
		for j in 3:
			out.append(points[i].cubic_interpolate(points[i + 1], a, d, j / 3.0))
	out.append(points[-1])
	if grow != 0.0:
		var wide := out.duplicate()
		for i in out.size():
			var along := (out[(i + 1) % out.size()] - out[posmod(i - 1, out.size())]).normalized()
			wide[i] = out[i] + Vector2(along.y, -along.x) * grow
		return wide
	return out


## A flat thing with that outline and rounded edges.
static func _slab(k: MeshKit, low: float, high: float, bevel: float, col: Color, grow := 0.0, turn := Transform3D.IDENTITY) -> void:
	var rows: Array = []
	for step: Array in [[low, -bevel], [low + bevel, 0.0], [high - bevel, 0.0], [high, -bevel]]:
		rows.append([step[0], _outline(grow + step[1])])
	var middle := turn * Vector3(0.1, (low + high) * 0.5, 0.35)
	var n: int = rows[0][1].size()
	for r in 3:
		for i in n:
			var j := (i + 1) % n
			var p: PackedVector2Array = rows[r][1]
			var q: PackedVector2Array = rows[r + 1][1]
			var a := turn * Vector3(p[i].x, rows[r][0], p[i].y)
			var b := turn * Vector3(p[j].x, rows[r][0], p[j].y)
			var c := turn * Vector3(q[j].x, rows[r + 1][0], q[j].y)
			var d := turn * Vector3(q[i].x, rows[r + 1][0], q[i].y)
			var out := ((a + b) * 0.5 - middle).normalized()
			k.quad_out(a, b, c, d, col, (a + c) * 0.5 - out)
	for r: int in [0, 3]:
		var p: PackedVector2Array = rows[r][1]
		var up := turn.basis.y * (1.0 if r == 3 else -1.0)
		var tris := Geometry2D.triangulate_polygon(p)
		for i in range(0, tris.size(), 3):
			var a := turn * Vector3(p[tris[i]].x, rows[r][0], p[tris[i]].y)
			var b := turn * Vector3(p[tris[i + 1]].x, rows[r][0], p[tris[i + 1]].y)
			var c := turn * Vector3(p[tris[i + 2]].x, rows[r][0], p[tris[i + 2]].y)
			k.tri_out(a, b, c, col, (a + b + c) / 3.0 - up)


static func _piano(k: MeshKit) -> void:
	# Three fat turned legs.
	for at: Vector2 in [Vector2(0.62, -0.18), Vector2(-0.62, -0.18), Vector2(0.44, 0.96)]:
		k.blob(Vector3(at.x, 0.055, at.y), Vector3(0.075, 0.055, 0.075), BRASS, 6, 12)
		k.rod(Vector3(at.x, 0.09, at.y), Vector3(at.x, 0.36, at.y), 0.052, 0.092, 12, MILK)
		k.blob(Vector3(at.x, 0.40, at.y), Vector3(0.118, 0.07, 0.118), MILK, 7, 14)
		k.rod(Vector3(at.x, 0.44, at.y), Vector3(at.x, 0.60, at.y), 0.082, 0.112, 12, MILK)
	# Pedals on a lyre.
	for x: float in [-0.09, 0.09]:
		k.rod(Vector3(x, 0.12, 0.02), Vector3(x * 1.5, 0.60, 0.06), 0.022, 0.026, 8, HONEY)
	Homely._soft(k, Vector3(0, 0.115, 0.0), Vector3(0.36, 0.09, 0.15), 0.04, MILK)
	for x: float in [-0.10, 0.0, 0.10]:
		k.blob(Vector3(x, 0.085, -0.12), Vector3(0.03, 0.018, 0.085), BRASS, 5, 10)
	# The body, and what's in it.
	_slab(k, 0.58, 0.90, 0.05, MILK)
	_slab(k, 0.885, 0.905, 0.008, HONEY, -0.075)
	_slab(k, 0.90, 0.915, 0.005, BRASS, -0.19)
	for i in 11:
		var x := 0.58 - i * 0.105
		var far := 1.02 if x > 0.2 else (0.72 if x > -0.1 else 0.30)
		k.rod(Vector3(x, 0.926, -0.08), Vector3(x + 0.03, 0.926, far - 0.06 * (i % 2)), 0.007, 0.007, 4, CREAM)
	# The keys stand out in front, between two round cheeks.
	Homely._soft(k, Vector3(0, 0.655, -0.50), Vector3(1.62, 0.15, 0.44), 0.05, MILK)
	for s: float in [-1.0, 1.0]:
		Homely._soft(k, Vector3(s * 0.755, 0.755, -0.47), Vector3(0.13, 0.15, 0.42), 0.055, MILK)
	Homely._soft(k, Vector3(0, 0.735, -0.52), Vector3(1.38, 0.03, 0.34), 0.012, DARK)
	for i in 21:
		var x := 0.655 - i * 0.0655
		Homely._soft(k, Vector3(x, 0.752, -0.535), Vector3(0.0595, 0.036, 0.29), 0.012, Color("fffaf0"))
		if i % 7 not in [2, 6] and i < 20:
			Homely._soft(k, Vector3(x - 0.033, 0.779, -0.475), Vector3(0.034, 0.03, 0.17), 0.011, DARK)
	Homely._soft(k, Vector3(0, 0.83, -0.355), Vector3(1.40, 0.17, 0.05), 0.022, HONEY)
	k.blob(Vector3(0, 0.835, -0.385), Vector3(0.085, 0.045, 0.012), BRASS, 5, 12)
	# Music on a stand.
	var lean := Basis(Vector3.RIGHT, 0.28)
	Homely._soft(k, Vector3(0, 0.945, -0.20), Vector3(0.78, 0.035, 0.12), 0.015, HONEY)
	Homely._soft(k, Vector3(0, 1.09, -0.135), Vector3(0.74, 0.29, 0.03), 0.013, HONEY, lean)
	for s: float in [-1.0, 1.0]:
		var at := Vector3(s * 0.128, 1.10, -0.162)
		Homely._soft(k, at, Vector3(0.24, 0.27, 0.014), 0.005, CREAM, lean * Basis(Vector3.UP, s * 0.06))
		for row in 4:
			var on := at + lean * Vector3(0, 0.085 - row * 0.055, -0.013)
			k.box(on, Vector3(0.19, 0.005, 0.003), HONEY, lean)
			for n in 3:
				k.blob(on + lean * Vector3(-0.07 + n * 0.06 + 0.012 * (row % 2), 0.010 - 0.008 * (n % 2), -0.003), Vector3(0.010, 0.008, 0.004), DARK, 4, 6)
	# The lid, propped open on the side of the high notes.
	var hinge := Transform3D(Basis.IDENTITY, Vector3(0.80, 0.905, 0)) * Transform3D(Basis(Vector3.BACK, -0.62), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(-0.80, -0.905, 0))
	_slab(k, 0.905, 0.955, 0.02, MILK, 0.012, hinge)
	_slab(k, 0.897, 0.907, 0.004, HONEY, -0.045, hinge)
	k.rod(Vector3(-0.60, 0.90, 0.25), hinge * Vector3(-0.50, 0.90, 0.22), 0.017, 0.015, 8, BRASS)
	for z: float in [0.05, 0.75]:
		k.rod(Vector3(0.808, 0.905, z - 0.07), Vector3(0.808, 0.905, z + 0.07), 0.022, 0.022, 8, BRASS)
	# The bench, long enough for two.
	for x: float in [-0.62, 0.62]:
		for z: float in [-0.13, 0.13]:
			k.rod(Vector3(x * 1.04, 0, BENCH + z * 1.1), Vector3(x, 0.36, BENCH + z), 0.034, 0.05, 9, MILK)
	Homely._soft(k, Vector3(0, 0.355, BENCH), Vector3(1.48, 0.10, 0.44), 0.04, MILK)
	Homely._cushion(k, Vector3(0, 0.435, BENCH), Vector3(1.44, 0.14, 0.42), PLUM)
	for x: float in [-0.36, 0.0, 0.36]:
		k.blob(Vector3(x, 0.503, BENCH), Vector3(0.026, 0.012, 0.026), BRASS, 4, 8)


## Where a paw lies on the keys, counted from the middle of the piano. Whoever plays has the high notes on -X.
static func key(paw: int, t: float, beat: float, going: float, note: int) -> Vector3:
	var pace := beat * (2.0 if paw == 0 else 1.0)
	var step := floorf(t / pace)
	var part := fposmod(t, pace) / pace
	var wander := sin(step * 2.4 + paw * 1.7)
	var x := 0.27 + 0.13 * wander if paw == 0 else -0.24 - 0.14 * wander
	if note >= 0 and paw == 1:
		x = 0.10 - 0.62 * float(note) / Tunes.NOTES
	return KEYS + Vector3(x if going > 0.01 else signf(x) * 0.26, 0.012 + 0.055 * sin(PI * smoothstep(0.25, 1.0, part)) * going, 0.0)


# ------------------------------------------------------------------ the clock

static func _clock(k: MeshKit) -> void:
	for x: float in [-0.33, 0.33]:
		for z: float in [-0.16, 0.18]:
			k.blob(Vector3(x, 0.06, z), Vector3(0.08, 0.06, 0.08), BRASS, 6, 12)
	Homely._soft(k, Vector3(0, 0.235, 0), Vector3(0.88, 0.28, 0.56), 0.07, OAK)
	Homely._soft(k, Vector3(0, 0.40, 0), Vector3(0.80, 0.08, 0.50), 0.035, HONEY)
	# The case is a frame, so the pendulum swings in the dark behind it.
	Homely._soft(k, Vector3(0, 0.90, -0.10), Vector3(0.64, 1.0, 0.22), 0.05, DARK)
	for s: float in [-1.0, 1.0]:
		Homely._soft(k, Vector3(s * 0.275, 0.90, 0.01), Vector3(0.14, 1.0, 0.42), 0.05, OAK)
		k.rod(Vector3(s * 0.275, 0.50, 0.215), Vector3(s * 0.275, 1.32, 0.215), 0.032, 0.032, 9, HONEY)
	Homely._soft(k, Vector3(0, 0.475, 0.01), Vector3(0.62, 0.11, 0.42), 0.04, OAK)
	Homely._soft(k, Vector3(0, 1.36, 0.01), Vector3(0.62, 0.14, 0.42), 0.04, OAK)
	# The head: a big round face in a round case, with a wave on top.
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	Homely._soft(k, Vector3(0, 1.80, 0), Vector3(0.88, 0.80, 0.42), 0.19, OAK)
	k.rod(Vector3(0, 1.80, 0.17), Vector3(0, 1.80, 0.225), 0.36, 0.36, 28, CREAM)
	Homely._hoop(k, Vector3(0, 1.80, 0.222), 0.355, 0.038, BRASS, flat, 28)
	for i in 12:
		var way := Vector3.UP.rotated(Vector3.BACK, -TAU * i / 12.0)
		k.blob(FACE + way * 0.275 + Vector3.BACK * 0.002, Vector3.ONE * (0.026 if i % 3 == 0 else 0.015), OAK if i % 3 else PLUM, 4, 8)
	Homely._soft(k, Vector3(0, 2.18, 0), Vector3(0.70, 0.10, 0.36), 0.045, HONEY)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.20, 2.235, 0), Vector3(0.17, 0.075, 0.13), OAK, 7, 14)
	k.blob(Vector3(0, 2.27, 0), Vector3(0.085, 0.085, 0.085), BRASS, 7, 14)


## The pendulum, from `up` metres over the ground, as the shader turns it round its own height.
static func _bob(k: MeshKit, _up: float) -> void:
	k.rod(Vector3(0, 1.30, 0.10), Vector3(0, 0.72, 0.10), 0.014, 0.014, 8, BRASS)
	k.blob(Vector3(0, 0.72, 0.10), Vector3(0.115, 0.115, 0.03), BRASS, 7, 16)
	k.blob(Vector3(0, 0.72, 0.125), Vector3(0.07, 0.07, 0.014), CREAM, 6, 14)


# ------------------------------------------------------------------ the rug

static func _rug(k: MeshKit) -> void:
	var rings := [[1.36, CREAM], [1.24, PLUM], [0.98, ROSE], [0.92, CREAM], [0.52, TEAL], [0.44, CREAM]]
	for r in rings.size():
		var wide: float = rings[r][0]
		var next: float = rings[r + 1][0] if r + 1 < rings.size() else 0.0
		var y := 0.030 + r * 0.0012
		for i in 48:
			var a := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / 48.0)
			var b := Vector3.RIGHT.rotated(Vector3.UP, TAU * (i + 1) / 48.0)
			var up := Vector3.UP * y
			if next > 0.0:
				k.quad_out(a * wide + up, b * wide + up, b * next + up, a * next + up, rings[r][1], Vector3.DOWN * 9.0)
			else:
				k.tri_out(a * wide + up, b * wide + up, up, rings[r][1], Vector3.DOWN * 9.0)
	# Round scallops along the edge, and a shell in every one of them.
	for i in 24:
		var turn := Basis(Vector3.UP, TAU * i / 24.0)
		k.blob(turn * Vector3(1.315, 0.014, 0), Vector3(0.10, 0.021, 0.175), CREAM, 5, 12)
	for i in 12:
		var turn := Basis(Vector3.UP, TAU * i / 12.0)
		_scallop(k, turn, Vector3(1.10, 0.036, 0), 0.105, CREAM if i % 2 else BRASS)
	for i in 8:
		var turn := Basis(Vector3.UP, TAU * i / 8.0)
		var fish := TEAL if i % 2 else PLUM
		k.blob(turn * Vector3(0.72, 0.036, 0), Vector3(0.062, 0.006, 0.105), fish, 4, 12)
		k.tri_out(turn * Vector3(0.72, 0.043, 0.055), turn * Vector3(0.785, 0.040, 0.175), turn * Vector3(0.655, 0.040, 0.175), fish, Vector3.DOWN * 9.0)
	_scallop(k, Basis.IDENTITY, Vector3(0, 0.040, 0.15), 0.30, ROSE)


static func _scallop(k: MeshKit, turn: Basis, at: Vector3, size: float, col: Color) -> void:
	for j in 5:
		var a := (j - 2) * 0.40
		var way := Vector3(cos(a), 0, sin(a)) if size < 0.2 else Vector3(sin(a), 0, -cos(a))
		var long := Basis(Vector3.UP, -a if size < 0.2 else -a + PI * 0.5)
		var lift := Vector3.UP * 0.0012 * (j % 2)      # neighbours overlap: never in one plane
		_leaf(k, turn * (at + lift + way * size * 0.45 - (Vector3.RIGHT * size * 0.45 if size < 0.2 else Vector3.ZERO)), turn * long, Vector3(size * 0.52, 0.004, size * 0.17), col.lightened(0.05 * (j % 2)))


static func _leaf(k: MeshKit, at: Vector3, turn: Basis, r: Vector3, col: Color) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		var up := Vector3.UP * r.y
		k.tri_out(at + up, at + up + turn * Vector3(cos(a) * r.x, 0, sin(a) * r.z), at + up + turn * Vector3(cos(b) * r.x, 0, sin(b) * r.z), col, at + Vector3.DOWN * 9.0)


# ------------------------------------------------------------------ the chandelier

const ARMS := 6

static func _chandelier(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.75, 0), Vector3(0.17, 0.035, 0.17), BRASS, 6, 16)
	k.rod(Vector3(0, 0.62, 0), Vector3(0, 0.76, 0), 0.026, 0.022, 9, BRASS)
	k.blob(Vector3(0, 0.56, 0), Vector3(0.12, 0.14, 0.12), BRASS, 9, 16)
	k.blob(Vector3(0, 0.36, 0), Vector3(0.155, 0.10, 0.155), CREAM, 8, 16)
	k.blob(Vector3(0, 0.27, 0), Vector3(0.07, 0.05, 0.07), BRASS, 6, 12)
	for i in ARMS:
		var turn := Basis(Vector3.UP, TAU * i / ARMS)
		var line: Array[Vector3] = []
		for p: Vector2 in [Vector2(0.08, 0.50), Vector2(0.20, 0.36), Vector2(0.38, 0.28), Vector2(0.54, 0.34), Vector2(0.60, 0.46)]:
			line.append(turn * Vector3(p.x, p.y, 0))
		Homely._path(k, line, 0.021, BRASS)
		k.blob(turn * Vector3(0.60, 0.48, 0), Vector3(0.115, 0.032, 0.115), BRASS, 6, 14)
	Homely._hoop(k, Vector3(0, 0.40, 0), 0.545, 0.013, BRASS, Basis.IDENTITY, 36)


## Round lamps like buds, one on every arm.
static func _flames(k: MeshKit) -> void:
	for i in ARMS:
		var at := Basis(Vector3.UP, TAU * i / ARMS) * Vector3(0.60, 0.59, 0)
		k.blob(at, Vector3(0.082, 0.105, 0.082), MeshKit.glow(LAMP, 0.95), 8, 14)


## Glass beads that hang between the arms.
static func _drops(k: MeshKit) -> void:
	for i in ARMS * 3:
		var a := TAU * i / (ARMS * 3)
		var long := 0.10 if i % 3 else 0.05
		var at := Vector3(cos(a) * 0.545, 0.38, sin(a) * 0.545)
		k.rod(at, at - Vector3.UP * long, 0.004, 0.004, 4, BRASS)
		k.blob(at - Vector3.UP * (long + 0.035), Vector3(0.026, 0.040, 0.026), Color("cdeef0"), 5, 8)
	for i in 9:
		var a := TAU * i / 9.0
		k.blob(Vector3(cos(a) * 0.14, 0.25, sin(a) * 0.14), Vector3(0.022, 0.036, 0.022), Color("cdeef0"), 5, 8)
	k.blob(Vector3(0, 0.175, 0), Vector3(0.045, 0.062, 0.045), Color("bfe6ee"), 6, 10)


# ------------------------------------------------------------------ standing in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	p.parts["body"] = body
	match p.kind:
		GrandData.TOWER:
			Tower.furnish(base, p, root, body)
			return
		GrandData.SOFA:
			base._mesh(root, Pieces.plain(p.kind))
			base._block(body, Vector3(0, 0.35, -1.19), Vector3(3.4, 0.33, 0.92))
			base._block(body, Vector3(-1.19, 0.35, 0.47), Vector3(0.92, 0.33, 2.4))
			base._block(body, Vector3(0, 0.77, -1.58), Vector3(3.4, 0.62, 0.26))
			base._block(body, Vector3(-1.58, 0.77, 0.1), Vector3(0.26, 0.62, 3.1))
			base._block(body, Vector3(1.64, 0.55, -1.18), Vector3(0.22, 0.42, 0.9))
			base._block(body, Vector3(-1.18, 0.55, 1.64), Vector3(0.9, 0.42, 0.22))
		GrandData.PIANO:
			base._mesh(root, Pieces.plain(p.kind))
			base._block(body, Vector3(0, 0.46, 0.0), Vector3(1.62, 0.92, 0.80))
			base._block(body, Vector3(0.42, 0.46, 0.80), Vector3(0.76, 0.92, 0.86))
			base._block(body, Vector3(0, 0.68, -0.52), Vector3(1.62, 0.22, 0.42))
			base._block(body, Vector3(0.15, 1.2, 0.35), Vector3(1.2, 0.56, 0.9), Basis(Vector3.BACK, -0.62))
			base._block(body, Vector3(0, 0.25, BENCH), Vector3(1.46, 0.5, 0.42))
		GrandData.CLOCK:
			base._mesh(root, _once("clock_case", _clock))
			var hour := Homely._move(base, p, root, _once("clock_hour", func(k: MeshKit) -> void: Homely._clock_hand(k, Vector3.ZERO, 0.15, 0.024)), Homely.Move.HOUR)
			hour.position = FACE + Vector3.BACK * 0.015
			var minute := Homely._move(base, p, root, _once("clock_minute", func(k: MeshKit) -> void: Homely._clock_hand(k, Vector3.ZERO, 0.225, 0.016)), Homely.Move.MINUTE)
			minute.position = FACE + Vector3.BACK * 0.03
			Homely._move(base, p, root, _once("clock_bob", _bob.bind(0.0)), Homely.Move.PENDULUM, 1.30)
			base._block(body, Vector3(0, 0.72, 0), Vector3(0.80, 1.44, 0.50))
			base._block(body, Vector3(0, 1.82, 0), Vector3(0.88, 0.88, 0.44))
		GrandData.RUG:
			base._mesh(root, Pieces.plain(p.kind))
			base._block(body, Vector3(0, 0.014, 0), Vector3(2.0, 0.028, 2.0))
			base._block(body, Vector3(0, 0.014, 0), Vector3(2.0, 0.028, 2.0), Basis(Vector3.UP, PI * 0.25))
		GrandData.CHANDELIER:
			var size: Vector3 = Pieces.LIST[p.kind].size
			var long := maxf(0.0, ceiling(base, p.pos) - p.pos.y - size.y)
			base._mesh(root, _once("chandelier_frame", func(k: MeshKit) -> void:
				_chandelier(k)
				_drops(k)))
			if long > 0.03 and is_finite(long):        # the ceiling may be gone
				base._mesh(root, _once("chandelier_chain%d" % roundi(long * 20.0), func(k: MeshKit) -> void:
					k.rod(Vector3(0, size.y - 0.02, 0), Vector3(0, size.y + long, 0), 0.016, 0.016, 7, BRASS)
					for i in int(long / 0.16):
						k.blob(Vector3(0, size.y + 0.10 + i * 0.16, 0), Vector3(0.036, 0.05, 0.036), BRASS, 5, 9)
					k.blob(Vector3(0, size.y + long - 0.02, 0), Vector3(0.15, 0.04, 0.15), BRASS, 6, 14)))
			var glow := base._mesh(root, _once("chandelier_flames", _flames))
			glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts["glow"] = glow
			p.parts["light"] = base._glow(root, Vector3(0, 0.35, 0), Color("ffd9a0"), 13.0, 2.1)
			base._block(body, Vector3(0, 0.45, 0), Vector3(1.2, 0.5, 1.2))
			body.collision_layer = SIGHT             # nobody hits their head on it


## A layer only the look of the paws runs into. Nobody walks into it.
const SIGHT := Trees.PICK_LAYER


static func dress(base: Base, p: Base.Piece) -> void:
	if p.kind == GrandData.CHANDELIER:
		p.parts.glow.visible = p.data.get("on", true) and not p.data.get("neighbour_dark", false)
		p.parts.light.visible = p.parts.glow.visible
	elif p.kind == GrandData.TOWER:
		Tower.dress(base, p)


# ------------------------------------------------------------------ sitting

static func many(kind: String) -> int:
	return SEATS[kind].size() if SEATS.has(kind) else 2


static func seat(p: Base.Piece, side: int) -> Vector3:
	if p.kind == FairData.WHEEL:
		return FairWheel.seat(p, side)
	var at: Vector3 = SEATS[p.kind][clampi(side, 0, SEATS[p.kind].size() - 1)][0]
	return p.pos + (at + Vector3.UP * (float(Pieces.LIST[p.kind].seat) - 0.34)).rotated(Vector3.UP, p.yaw)


## Which way somebody on that place looks.
static func turn(p: Base.Piece, side: int) -> float:
	return p.yaw + PI + float(SEATS[p.kind][clampi(side, 0, SEATS[p.kind].size() - 1)][1])


## Of the places that are free, the one we stand at.
static func nearest(p: Base.Piece, free: Array, from: Vector3) -> int:
	var best: int = free[0]
	for side: int in free:
		if seat(p, side).distance_squared_to(from) < seat(p, best).distance_squared_to(from):
			best = side
	return best


## Where to stand up from it: in front of the seat, else in front of another one.
static func ways_out(p: Base.Piece, from: Vector3) -> Array:
	var sides: Array = range(SEATS[p.kind].size())
	sides.sort_custom(func(a: int, b: int) -> bool: return seat(p, a).distance_squared_to(from) < seat(p, b).distance_squared_to(from))
	return sides.map(func(side: int) -> Vector3:
		var row: Array = SEATS[p.kind][side]
		return (row[0] as Vector3) + Vector3.BACK.rotated(Vector3.UP, row[1]) * 0.98)


# ------------------------------------------------------------------ room round it

## An L leaves its corner free for a table: do these two really touch?
static func apart(kind: String, pos: Vector3, yaw: float, half: Vector3, p: Base.Piece) -> bool:
	if kind != GrandData.SOFA and p.kind != GrandData.SOFA:
		return false
	for a: Array in _boxes(kind, pos, yaw, half):
		for b: Array in _boxes(p.kind, p.pos, p.yaw, Base.size_of(p.kind, p.data) * 0.5):
			if Base._overlap(a[0], a[1], a[2], b[0], b[1], b[2]):
				return false
	return true


static func _boxes(kind: String, pos: Vector3, yaw: float, half: Vector3) -> Array:
	if kind != GrandData.SOFA:
		return [[pos, yaw, half]]
	return [[pos + Vector3(0, 0, -1.22).rotated(Vector3.UP, yaw), yaw, Vector3(1.75, 0.5, 0.53)], [pos + Vector3(-1.22, 0, 0.53).rotated(Vector3.UP, yaw), yaw, Vector3(0.53, 0.5, 1.22)]]


# ------------------------------------------------------------------ hanging

## The ceiling over a spot, INF where there's none it could hang from.
static func ceiling(base: Base, at: Vector3) -> float:
	var up := Vector3i(0, 1, 0)
	var c := Pieces.cell_of(at + Vector3.UP * 0.2)
	if base.reef.lofts.has(c):
		c -= up
	var middle := Pieces.center(c)
	var off := Vector2(at.x - middle.x, at.z - middle.z)
	match ReefRooms.kind_at(base, c):
		ReefHome.DOME:
			var dome := base.piece_in(Base.key(c, 1))
			var from := dome.pos if dome.pos != Vector3.ZERO else Pieces.center(dome.cell)
			var far := Vector2(at.x - from.x, at.z - from.z).length() / ReefShape.DOME
			return from.y + ReefShape.DOME_WAIST + (ReefShape.DOME_TALL - ReefShape.DOME_WAIST) * sqrt(1.0 - far * far) - 0.06 if far < 0.62 else INF
		ReefHome.TUNNEL:
			return middle.y + TunnelLooks.TALL - 0.05 if off.length() < 0.06 else INF
		ReefHome.POD:
			var pod := base.piece_in(Base.key(c, 1))
			if ReefRooms.leads(base, c) or off.length() > 0.06:
				return INF
			return middle.y + ReefRooms.shape_of(base, c).roof(Vector2.ZERO) - 0.05 if pod != null else INF
		"dug":
			return middle.y + 2.34
	for l in range(1, 4):
		var over := c + up * l
		if Pieces.role(base.kind_in(Base.key(over, 0))) in ["floor", "hatch"]:
			return Pieces.level_y(over.y) - 0.14
		if Pieces.role(base.kind_in(Base.key(over, 1))) == "roof":
			return Pieces.level_y(over.y) + Pieces.ROOF_RISE - 0.11 if off.length() < 0.06 else INF
	return INF


## Its lower end, for a ceiling that high: under a low one right below it, in a hall on a chain.
static func hangs_at(floor_y: float, top: float) -> float:
	return minf(top - float(Pieces.LIST[GrandData.CHANDELIER].size.y), floor_y + 2.55)


static func why_not(base: Base, kind: String, pos: Vector3) -> Variant:
	if kind == GrandData.TOWER:
		return Tower.why_not(base, pos)
	if kind != GrandData.CHANDELIER:
		return null
	var top := ceiling(base, pos)
	if not is_finite(top):
		return "Hang it from a ceiling, a roof or the middle of a dome"
	var c := Pieces.cell_of(pos + Vector3.UP * 0.2)
	if base.reef.lofts.has(c):
		c.y -= 1
	if absf(hangs_at(Pieces.level_y(c.y), top) - pos.y) > 0.06:
		return "Hang it from a ceiling, a roof or the middle of a dome"
	for p: Base.Piece in base.pieces.values():
		if Pieces.LIST[p.kind].slot != "free" or Vector2(p.pos.x - pos.x, p.pos.z - pos.z).length() > 4.0:
			continue
		if p.pos.y < pos.y + 0.9 and p.pos.y + Base.size_of(p.kind, p.data).y > pos.y + 0.1 and Vector2(p.pos.x - pos.x, p.pos.z - pos.z).length() < 0.62 + maxf(Base.size_of(p.kind, p.data).x, Base.size_of(p.kind, p.data).z) * 0.4:
			return "The %s is in the way" % str(Pieces.LIST[p.kind].name).to_lower()
	return ""


## The hammer looks at a spot: which ceiling is over it? In a small room it goes to the middle.
static func aim(b: Builder, eye: Vector3, look: Vector3, hit: Dictionary) -> void:
	var base := b.player.world.base
	var at: Vector3 = hit.position - look * 0.3 if not hit.is_empty() else eye + look * 3.0
	var c := Pieces.cell_of(Vector3(at.x, eye.y - 0.2, at.z))
	var floor_y := Pieces.level_y(c.y)
	b._yaw = snappedf(b.player.yaw, PI / 6)
	for spot: Vector2 in [Vector2(snappedf(at.x, 0.25), snappedf(at.z, 0.25)), Vector2(Pieces.center(c).x, Pieces.center(c).z)]:
		var from := Vector3(spot.x, floor_y, spot.y)
		var top := ceiling(base, from)
		b._pos = Vector3(spot.x, hangs_at(floor_y, top) if is_finite(top) else eye.y + 0.6, spot.y)
		b.why = base.why_not(b.kind, Vector3i.ZERO, 0, b._pos, b._yaw)
		if b.why.is_empty():
			return


## Does a chandelier hang under this dome? Then its string of shells makes way.
static func hangs_in(base: Base, dome: Base.Piece) -> bool:
	return base.pieces.values().any(func(p: Base.Piece) -> bool: return p.kind == GrandData.CHANDELIER and Vector2(p.pos.x - dome.at().x, p.pos.z - dome.at().z).length() < 1.6 and absf(p.pos.y - dome.at().y - 2.6) < 1.5)


## What holds a chandelier can't go while it hangs there.
static func holds(base: Base, p: Base.Piece) -> String:
	if Pieces.role(p.kind) not in ["floor", "hatch", "roof", "pod", "dug"]:
		return ""
	for f: Base.Piece in base.pieces.values():
		if f.kind == GrandData.CHANDELIER:
			var top := ceiling(base, f.pos)
			var c := Pieces.cell_of(Vector3(f.pos.x, top + 0.2, f.pos.z)) if is_finite(top) else Vector3i.ZERO
			if is_finite(top) and (p.cell == c or p.cell == c - Vector3i(0, 1, 0) or ReefRooms.cells(p.kind, p.cell).has(Pieces.cell_of(f.pos))) and (Pieces.role(p.kind) in ["pod", "dug"] or absf(Pieces.level_y(p.cell.y) - top) < 1.2):
				return "Take down the chandelier first"
		elif f.kind == GrandData.TOWER and Pieces.LIST[p.kind].slot == "plane" and absf(Pieces.level_y(p.cell.y) - f.pos.y) < 0.4 and Vector2(p.at().x - f.pos.x, p.at().z - f.pos.z).length() < Tower.FOOT + 1.4:
			return "The lighthouse is standing on it"
	return ""


static var _quarter := -1


## The clock strikes at six, noon, six and midnight, softly, for whoever is near.
static func strike(base: Base) -> void:
	var now := floori(Clock.part() * 4.0)
	if now == _quarter:
		return
	var first := _quarter < 0
	_quarter = now
	var ear := base.get_viewport().get_camera_3d()
	if first or ear == null or not Net.active:
		return
	for p: Base.Piece in base.pieces.values():
		if p.kind == GrandData.CLOCK and p.pos.distance_to(ear.global_position) < 16.0:
			Sfx.play_at("clock_strike", p.pos + Vector3.UP * 1.6, -9.0, 1.0, 18.0)
			return
