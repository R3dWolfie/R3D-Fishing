class_name PopcornLooks
extends RefCounted
## A round glass cart on two wheels: striped roof, a copper kettle under it, a crank at its side.

const FLOOR := 0.90                 # what the popcorn lies on
const HEAP := 0.40                  # how high a full glass is
const LEVELS := 8
const KETTLE := Vector3(0, 1.36, 0)
const CRANK := Vector3(0.47, 1.02, 0.10)
const SHELF := Vector3(0.0, 0.90, 0.44)
const RED := Color("d9605a")
const WHITE := Color("fff3dc")


static func build(k: MeshKit) -> void:
	cart(k)
	var part := MeshKit.new()
	crank(part)
	_join(k, part, CRANK)
	bulbs(k)
	part = MeshKit.new()
	heap(part, 6)
	_join(k, part, Vector3.UP * FLOOR)


static func _join(k: MeshKit, part: MeshKit, at: Vector3) -> void:
	for i in part.verts.size():
		k.verts.append(part.verts[i] + at)
	k.norms.append_array(part.norms)
	k.cols.append_array(part.cols)


static func cart(k: MeshKit) -> void:
	# The box is a barrel lying across, painted, with a shelf round the glass.
	Homely._soft(k, Vector3(0, 0.54, 0), Vector3(0.86, 0.46, 0.60), 0.16, RED)
	Homely._soft(k, Vector3(0, 0.52, 0.292), Vector3(0.58, 0.26, 0.04), 0.018, WHITE)
	for i in 3:
		_piece(k, Vector3(-0.14 + 0.14 * i, 0.52 + 0.015 * (i % 2), 0.325), 2.2, i)
	RoundLooks._board(k, Vector3(0, 0.795, 0), Vector3(1.00, 0.060, 0.76), 0.30, 0.026, LivelyLooks.HONEY)
	KitchenLooks.profile(k, Vector3(0, 0.82, 0), [Vector2(0.405, 0.0), Vector2(0.418, 0.030), Vector2(0.405, 0.062), Vector2(0.372, 0.070), Vector2(0.0, 0.072)], LivelyLooks.BRASS, 1.0, 36)
	# Two big wheels with spokes, and a leg in front of them.
	for s: float in [-1.0, 1.0]:
		var hub := Vector3(s * 0.485, 0.31, -0.06)
		var turn := Basis(Vector3.BACK, PI * 0.5)
		k.hoop(hub, 0.265, 0.034, LivelyLooks.BARK, turn, 32, 9)
		k.hoop(hub, 0.232, 0.016, LivelyLooks.HONEY, turn, 32, 7)
		for i in 8:
			var a := TAU * i / 8.0
			k.rod(hub, hub + Vector3(0, cos(a), sin(a)) * 0.225, 0.014, 0.012, 7, LivelyLooks.HONEY)
		k.blob(hub, Vector3(0.050, 0.052, 0.052), LivelyLooks.BRASS, 7, 14)
		k.rod(Vector3(s * 0.30, 0.36, 0.20), Vector3(s * 0.32, 0.045, 0.22), 0.034, 0.028, 9, LivelyLooks.BARK)
		k.blob(Vector3(s * 0.32, 0.035, 0.22), Vector3(0.044, 0.036, 0.044), LivelyLooks.BARK, 5, 10)
	k.rod(Vector3(-0.46, 0.31, -0.06), Vector3(0.46, 0.31, -0.06), 0.026, 0.026, 9, LivelyLooks.BARK)
	# A push bar on the left.
	Homely._path(k, [Vector3(-0.40, 0.70, -0.20), Vector3(-0.54, 0.80, -0.20), Vector3(-0.565, 0.84, -0.10), Vector3(-0.565, 0.84, 0.10), Vector3(-0.54, 0.80, 0.20), Vector3(-0.40, 0.70, 0.20)], 0.022, LivelyLooks.HONEY)
	# Posts, and a round striped roof with a frill.
	for i in 6:
		var a: float = TAU * (i + 0.5) / 6.0
		k.rod(Vector3(cos(a) * 0.392, 0.88, sin(a) * 0.392), Vector3(cos(a) * 0.392, 1.60, sin(a) * 0.392), 0.013, 0.013, 8, LivelyLooks.BRASS)
	var rows := [Vector2(0.400, 1.560), Vector2(0.462, 1.590), Vector2(0.470, 1.625), Vector2(0.415, 1.700), Vector2(0.310, 1.770), Vector2(0.170, 1.822), Vector2(0.0, 1.840)]
	for i in 32:
		var col := RED if (i / 2) % 2 == 0 else WHITE
		for j in rows.size() - 1:
			var quad: Array[Vector3] = []
			for at: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = TAU * at[0] / 32.0
				quad.append(Vector3(cos(a) * rows[at[1]].x, rows[at[1]].y, sin(a) * rows[at[1]].x))
			k.quad_out(quad[0], quad[1], quad[2], quad[3], col, Vector3(0, 1.58, 0))
		if i % 2 == 0:
			var a := TAU * (i + 1) / 32.0
			k.blob(Vector3(cos(a) * 0.452, 1.575, sin(a) * 0.452), Vector3(0.048, 0.040, 0.048), WHITE if col == RED else RED, 5, 9)
	k.rod(Vector3(0, 1.82, 0), Vector3(0, 1.875, 0), 0.018, 0.014, 8, LivelyLooks.BRASS)
	_piece(k, Vector3(0, 1.915, 0), 3.2, 1)
	# The kettle hangs from the roof.
	k.rod(Vector3(0, 1.60, 0), KETTLE + Vector3.UP * 0.10, 0.011, 0.011, 7, LivelyLooks.BRASS)
	KitchenLooks.profile(k, KETTLE, [Vector2(0.0, -0.085), Vector2(0.075, -0.075), Vector2(0.112, -0.030), Vector2(0.116, 0.020), Vector2(0.102, 0.055), Vector2(0.090, 0.050), Vector2(0.0, 0.020)], LivelyLooks.COPPER, 1.0, 22)
	Homely._path(k, [KETTLE + Vector3(-0.108, 0.03, 0), KETTLE + Vector3(-0.07, 0.10, 0), KETTLE + Vector3(0, 0.125, 0), KETTLE + Vector3(0.07, 0.10, 0), KETTLE + Vector3(0.108, 0.03, 0)], 0.008, LivelyLooks.BRASS)
	# Folded paper bags on the shelf in front.
	for i in 5:
		Homely._soft(k, Vector3(-0.17 + 0.004 * (i % 2), 0.832 + i * 0.011, 0.330), Vector3(0.10, 0.010, 0.075), 0.004, WHITE if i % 2 else RED.lightened(0.25), Basis(Vector3.UP, 0.10 * (i % 3)))
	# The crank's bearing.
	k.rod(Vector3(0.36, 1.02, 0.10), Vector3(0.455, 1.02, 0.10), 0.030, 0.026, 10, LivelyLooks.BRASS)


## Turns round X, its middle at the axle.
static func crank(k: MeshKit) -> void:
	k.hoop(Vector3(0.018, 0, 0), 0.105, 0.013, LivelyLooks.BRASS, Basis(Vector3.BACK, PI * 0.5), 24, 8)
	for i in 3:
		var a := TAU * i / 3.0
		k.rod(Vector3(0.018, 0, 0), Vector3(0.018, cos(a) * 0.10, sin(a) * 0.10), 0.009, 0.008, 7, LivelyLooks.BRASS)
	k.blob(Vector3(0.018, 0, 0), Vector3(0.024, 0.026, 0.026), LivelyLooks.BRASS, 6, 11)
	k.rod(Vector3(0.018, 0.105, 0), Vector3(0.088, 0.105, 0), 0.015, 0.019, 10, RED)
	k.blob(Vector3(0.090, 0.105, 0), Vector3(0.017, 0.020, 0.020), RED, 5, 10)


static func bulbs(k: MeshKit) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		k.blob(Vector3(cos(a) * 0.470, 1.628, sin(a) * 0.470), Vector3.ONE * 0.019, MeshKit.glow(Color("ffdf9a"), 0.92), 5, 9)


static func glass(k: MeshKit) -> void:
	for i in 36:
		var a := Vector3(cos(TAU * i / 36.0), 0, sin(TAU * i / 36.0)) * 0.380
		var b := Vector3(cos(TAU * (i + 1) / 36.0), 0, sin(TAU * (i + 1) / 36.0)) * 0.380
		k.quad_out(a + Vector3.UP * 0.885, b + Vector3.UP * 0.885, b + Vector3.UP * 1.575, a + Vector3.UP * 1.575, Color(1, 1, 1), Vector3(0, 1.2, 0))


## One piece: a burst of soft lumps with a bit of the shell on it.
static func _piece(k: MeshKit, at: Vector3, size: float, n: int) -> void:
	for i in 4:
		var a := i * 2.4 + n
		k.blob(at + Vector3(cos(a), 0.35 * sin(i * 1.9), sin(a)) * 0.0095 * size, Vector3.ONE * (0.0115 + 0.0018 * (i % 2)) * size, [Color("fffaf0"), Color("fff0c8"), Color("ffe6a6")][(i + n) % 3], 4, 7)
	k.blob(at - Vector3.UP * 0.006 * size, Vector3.ONE * 0.0085 * size, Color("e8a83c"), 4, 6)


static func kernel() -> ArrayMesh:
	return LivelyLooks.cached("popcorn_piece", func(k: MeshKit) -> void: _piece(k, Vector3.ZERO, 1.5, 1), false)


## A mound in the glass, `n` of LEVELS high.
static func heap(k: MeshKit, n: int) -> void:
	var high := HEAP * n / LEVELS
	var wide := 0.330 if n > 1 else 0.285
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(wide, 0.0), Vector2(wide, high * 0.66), Vector2(wide * 0.80, high * 0.84), Vector2(wide * 0.45, high * 0.95), Vector2(0.0, high)], Color("ffe9b8"), 1.0, 30)
	var many := 0
	var rows := maxi(1, roundi(high * 0.7 / 0.052))
	var rings: Array = []
	for i in rows:
		rings.append([wide + 0.006, 0.020 + i * 0.052, 34])
	rings.append_array([[wide * 0.90, high * 0.80, 30], [wide * 0.70, high * 0.93, 23], [wide * 0.48, high * 1.00, 16], [wide * 0.25, high * 1.05, 8], [0.0, high * 1.08, 1]])
	for ring: Array in rings:
		for i in ring[2]:
			var a: float = TAU * (i + 0.5 * (many % 2)) / ring[2] + many * 0.013
			var size := 0.031 + 0.005 * sin(many * 2.3)
			k.blob(Vector3(cos(a) * ring[0], ring[1] + 0.010 * sin(many * 1.9), sin(a) * ring[0]), Vector3(size, size * 0.86, size), [Color("fffaf0"), Color("fff0c8"), Color("ffe6a6"), Color("fff6dc")][many % 4], 4, 7)
			many += 1


## A striped paper bag, open at the top and full.
static func bag(k: MeshKit) -> void:
	var stripes := 20
	for i in stripes:
		var col := RED if (i / 2) % 2 == 0 else WHITE
		var ring := func(j: int, y: float, r: float) -> Vector3:
			var a := TAU * j / stripes + 0.1
			# A square with round corners, like a folded bag.
			var way := Vector2(cos(a), sin(a))
			var box := way / maxf(absf(way.x), absf(way.y))
			var at := way.lerp(box, 0.55) * r
			return Vector3(at.x, y, at.y * 0.8)
		var zig := 0.018 if i % 2 else -0.004
		var zag := 0.018 if (i + 1) % 2 else -0.004
		k.quad_out(ring.call(i, -0.24, 0.125), ring.call(i + 1, -0.24, 0.125), ring.call(i + 1, 0.10 + zag, 0.165), ring.call(i, 0.10 + zig, 0.165), col, Vector3(0, -0.05, 0))
		k.tri_out(Vector3(0, -0.24, 0), ring.call(i, -0.24, 0.125), ring.call(i + 1, -0.24, 0.125), WHITE.darkened(0.1), Vector3.ZERO)
	var n := 0
	for row: Array in [[0.125, 0.095, 9], [0.10, 0.130, 8], [0.045, 0.165, 5]]:
		for i in row[2]:
			var a: float = TAU * i / row[2] + row[1]
			_piece(k, Vector3(cos(a) * row[0], row[1], sin(a) * row[0] * 0.8), 3.4, n)
			n += 1
	k.blob(Vector3(0, 0.08, 0), Vector3(0.13, 0.07, 0.10), Color("ffe9b8"), 6, 12)
