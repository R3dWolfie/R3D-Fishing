class_name ScoopLooks
## The ice cream counter, the cones and glasses that come out of it, and swim rings. Parts that
## change, fruit in the press, juice in the jar, what's left in a tub, are put on by ScoopView.

const WOOD := Color("c98d5e")
const HONEY := Color("f0c48e")
const BARK := Color("7c5140")
const CREAM := Color("fdf0d6")
const CORAL := Color("ee8f7c")
const MINT := Color("8fcfbd")
const COPPER := Color("d98f5c")
const ICE := Color("d8f1f8")
const GOLD := Color("f2c24c")
const GLASS := Color("cfe9ee")
const WAFFLE := Color("dba35c")

const TOP := 0.90
const ROUND := 0.91
const SHADE := 1.30                 # the awning, from the pole to its edge
const EDGE := 2.06
const PEAK := 2.40
const GORES := 16
## Where you look for the press, the two tubs and the warm plate.
const PRESS := Vector3(-0.56, TOP, 0.06)
const TUB_AT: Array[Vector3] = [Vector3(-0.29, TOP, -0.47), Vector3(0.29, TOP, -0.47)]
const PLATE := Vector3(0.56, TOP, 0.06)
const PARTS: Array[Vector3] = [Vector3(-0.56, 1.18, 0.06), Vector3(-0.29, 0.98, -0.47), Vector3(0.29, 0.98, -0.47), Vector3(0.56, 1.05, 0.06)]
const JAR_LOW := TOP + 0.045
const JAR_HIGH := 0.27              # of the juice in a full jar
const CUP := TOP + 0.375            # the bottom of the cup the fruit lies in
const PLUNGE := 0.20                # how far the press comes down

## Cloth, second colour, and what's painted on: stripes, dots, a slice, stars.
const RINGS := [["fff4e2", "ea5a48", "stripes"], ["f7c42e", "fff3c4", "slice"], ["f27ea6", "fff4f0", "dots"], ["3fb79f", "fff4e2", "stripes"], ["4f9be0", "ffe88a", "stars"], ["ea4b45", "5aa845", "melon"]]
const TUBE := 0.142
const WAIST := 0.335               # where the ring sits on somebody
const ON_RING := WAIST + TUBE * 0.92 + 0.045

static var _mesh := {}


static func _cached(key: String, build_it: Callable, soft := true) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		if soft:
			k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


static func build(k: MeshKit, kind: String) -> bool:
	if kind != ScoopData.BAR:
		return false
	_counter(k)
	_press_frame(k)
	_plunger(k, PRESS)
	k.soften()
	_cloth(k)
	_hanging(k)
	return true


# ------------------------------------------------------------------ round shapes

## A shape turned on a wheel: [height, radius] from the foot to the rim.
static func _turned(k: MeshKit, at: Vector3, rows: Array, col: Color, sides := 28, paint := Callable()) -> void:
	for i in rows.size() - 1:
		var up := float(rows[i + 1][0]) - float(rows[i][0])
		var wide := float(rows[i + 1][1]) - float(rows[i][1])
		for s in sides:
			var a := TAU * s / sides
			var b := TAU * (s + 1) / sides
			var p := at + Vector3(cos(a) * rows[i][1], rows[i][0], sin(a) * rows[i][1])
			var q := at + Vector3(cos(b) * rows[i][1], rows[i][0], sin(b) * rows[i][1])
			var r := at + Vector3(cos(b) * rows[i + 1][1], rows[i + 1][0], sin(b) * rows[i + 1][1])
			var t := at + Vector3(cos(a) * rows[i + 1][1], rows[i + 1][0], sin(a) * rows[i + 1][1])
			var c: Color = paint.call(i, s) if paint.is_valid() else col
			# Going up is the outside, coming down again the inside of a cup.
			var mid := (a + b) * 0.5
			var out := Vector3(cos(mid) * up, -wide, sin(mid) * up).normalized()
			k.quad_out(p, q, r, t, c, (p + q + r + t) * 0.25 - out)


static func _counter(k: MeshKit) -> void:
	# A ring of fat little boards round a barrel, cream and coral like a beach hut.
	_turned(k, Vector3.ZERO, [[0.0, 0.70], [0.0, 0.76], [0.05, 0.80], [0.10, 0.76]], BARK, 32)
	var boards := 18
	for i in boards:
		var a := TAU * i / boards
		var c := CREAM if i % 2 else CORAL
		var dir := Vector3(cos(a), 0, sin(a))
		var r0 := 0.755
		for row: Array in [[0.09, 0.40, 0.0, 0.040], [0.38, 0.78, 0.040, 0.012]]:
			k.rod(dir * (r0 + float(row[2])) + Vector3.UP * row[0], dir * (r0 + float(row[3])) + Vector3.UP * row[1], 0.142, 0.142, 10, c, false)
		k.blob(dir * r0 + Vector3.UP * 0.10, Vector3(0.142, 0.05, 0.142), c, 5, 10)
	k.hoop(Vector3(0, 0.25, 0), 0.918, 0.026, COPPER, Basis.IDENTITY, 44, 8)
	k.hoop(Vector3(0, 0.62, 0), 0.918, 0.026, COPPER, Basis.IDENTITY, 44, 8)
	# The top: a thick round board with a soft rim, and a lighter ring let into it.
	_turned(k, Vector3.ZERO, [[0.775, 0.70], [0.775, 0.88], [0.80, 0.925], [0.84, 0.94], [0.88, 0.925], [TOP, 0.885], [TOP, 0.0]], HONEY, 40)
	k.hoop(Vector3(0, TOP + 0.001, 0), 0.80, 0.009, CREAM, Basis.IDENTITY, 40, 5)
	# A scallop shell on the front, so it's clear where the queue starts.
	var shell := Vector3(0, 0.38, 0.945)
	CafeLooks.scallop(k, shell, 0.21, 0.036, GOLD.lightened(0.25))
	# The pole.
	_turned(k, Vector3(0, TOP, 0), [[0.0, 0.10], [0.02, 0.10], [0.05, 0.055], [0.10, 0.042]], BARK, 14)
	k.rod(Vector3(0, TOP + 0.06, 0), Vector3(0, PEAK, 0), 0.036, 0.032, 12, CREAM)
	for i in 9:
		var y := TOP + 0.20 + i * 0.135
		k.rod(Vector3(0, y, 0), Vector3(0, y + 0.055, 0), 0.0385, 0.0385, 12, CORAL)
	k.blob(Vector3(0, PEAK + 0.03, 0), Vector3.ONE * 0.060, GOLD, 8, 12)
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		var out := Vector3(cos(a), 0, sin(a))
		k.rod(Vector3(0, 1.86, 0) + out * 0.03, Vector3(0, EDGE + 0.055, 0) + out * (SHADE - 0.16), 0.014, 0.012, 7, WOOD)
	for t: Vector3 in TUB_AT:
		_tub(k, t)
	_cones(k, Vector3(0.24, TOP, 0.53))
	_glasses(k, Vector3(-0.23, TOP, 0.55))


## A copper pail let into the counter, in a ring of ice.
static func _tub(k: MeshKit, at: Vector3) -> void:
	for i in 13:
		var a := TAU * i / 13.0
		var r := 0.215 + 0.012 * (i % 3)
		Homely._soft(k, at + Vector3(cos(a) * r, 0.022 + 0.007 * (i % 2), sin(a) * r), Vector3(0.082, 0.060, 0.078), 0.020, ICE.lightened(0.06 * (i % 3)), Basis(Vector3(0.3, 1, 0.2).normalized(), i * 1.7))
	_turned(k, at, [[0.0, 0.180], [0.085, 0.192], [0.100, 0.190], [0.100, 0.174], [0.030, 0.164], [0.030, 0.0]], COPPER, 24)


## Waffle cones, one in the other, in a small rack.
static func _cones(k: MeshKit, at: Vector3) -> void:
	for x: float in [-0.085, 0.085]:
		k.rod(at + Vector3(x, 0, 0), at + Vector3(x, 0.135, 0), 0.012, 0.012, 7, COPPER)
		k.blob(at + Vector3(x, 0.006, 0), Vector3(0.030, 0.012, 0.030), COPPER, 4, 9)
	k.hoop(at + Vector3.UP * 0.135, 0.062, 0.010, COPPER, Basis.IDENTITY, 16, 6)
	for x: float in [-1.0, 1.0]:
		k.rod(at + Vector3(x * 0.085, 0.135, 0), at + Vector3(x * 0.064, 0.135, 0), 0.010, 0.010, 6, COPPER)
	for i in 4:
		_waffle(k, at + Vector3.UP * (0.012 + i * 0.045), 0.17, 0.066, 0.010)


static func _waffle(k: MeshKit, tip: Vector3, high: float, wide: float, rim := 0.02) -> void:
	var sides := 14
	for i in sides:
		var a := TAU * i / sides
		var b := TAU * (i + 1) / sides
		var last := 0.10
		for j in 5:
			var t := [0.10, 0.30, 0.50, 0.70, 0.90, 1.0][j + 1] as float
			var p := tip + Vector3(cos(a) * wide * last, high * (last - 0.10) / 0.9, sin(a) * wide * last)
			var q := tip + Vector3(cos(b) * wide * last, high * (last - 0.10) / 0.9, sin(b) * wide * last)
			var r := tip + Vector3(cos(b) * wide * t, high * (t - 0.10) / 0.9, sin(b) * wide * t)
			var s := tip + Vector3(cos(a) * wide * t, high * (t - 0.10) / 0.9, sin(a) * wide * t)
			k.quad_out(p, q, r, s, WAFFLE if (i + j) % 2 else WAFFLE.darkened(0.13), tip + Vector3.UP * high * (last + t) * 0.45)
			last = t
	k.blob(tip, Vector3.ONE * wide * 0.12, WAFFLE.darkened(0.1), 4, 8)
	k.hoop(tip + Vector3.UP * high, wide, rim, WAFFLE.lightened(0.12), Basis.IDENTITY, 16, 6)


static func _glasses(k: MeshKit, at: Vector3) -> void:
	for p: Vector3 in [Vector3(-0.075, 0, 0.0), Vector3(0.055, 0, 0.035), Vector3(0.0, 0, -0.085)]:
		_turned(k, at + p, [[0.0, 0.0], [0.0, 0.036], [0.012, 0.040], [0.105, 0.050], [0.110, 0.050], [0.108, 0.044], [0.020, 0.036], [0.020, 0.0]], GLASS, 14)


## The copper frame of the press and the foot of the jar. The jar itself is glass.
static func _press_frame(k: MeshKit) -> void:
	var at := PRESS
	_turned(k, at, [[0.0, 0.205], [0.022, 0.212], [0.040, 0.195], [0.040, 0.0]], COPPER, 24)
	for s: float in [-1.0, 1.0]:
		var foot := at + Vector3(0, 0.02, s * 0.196)
		k.rod(foot, foot + Vector3.UP * 0.80, 0.017, 0.015, 9, COPPER)
		k.blob(foot + Vector3.UP * 0.80, Vector3.ONE * 0.032, GOLD, 6, 10)
	k.rod(at + Vector3(0, 0.80, -0.196), at + Vector3(0, 0.80, 0.196), 0.017, 0.017, 9, COPPER)
	k.blob(at + Vector3(0, 0.80, 0), Vector3(0.045, 0.035, 0.045), COPPER.darkened(0.1), 6, 12)
	# The cup with the holes, on top of the jar.
	_turned(k, at, [[0.350, 0.0], [0.350, 0.115], [0.375, 0.150], [0.455, 0.172], [0.468, 0.176], [0.468, 0.160], [0.385, 0.132], [0.378, 0.0]], COPPER.lightened(0.08), 24)
	for s: float in [-1.0, 1.0]:
		k.rod(at + Vector3(0, 0.42, s * 0.165), at + Vector3(0, 0.42, s * 0.196), 0.014, 0.014, 7, COPPER)


## The wooden stamp with its screw and handle, where it hangs when nobody pulls.
static func _plunger(k: MeshKit, at: Vector3) -> void:
	k.rod(at + Vector3(0, 0.655, 0), at + Vector3(0, 0.98, 0), 0.016, 0.016, 9, GOLD.darkened(0.12))
	_turned(k, at, [[0.615, 0.0], [0.615, 0.110], [0.628, 0.124], [0.655, 0.124], [0.668, 0.105], [0.672, 0.0]], WOOD, 20)
	k.rod(at + Vector3(-0.115, 0.985, 0), at + Vector3(0.115, 0.985, 0), 0.018, 0.018, 9, WOOD)
	for s: float in [-1.0, 1.0]:
		k.blob(at + Vector3(s * 0.125, 0.985, 0), Vector3.ONE * 0.032, CORAL, 6, 10)


static func plunger() -> ArrayMesh:
	return _cached("plunger", func(k: MeshKit) -> void: _plunger(k, Vector3.ZERO))


static func body() -> ArrayMesh:
	return _cached("body", func(k: MeshKit) -> void:
		_counter(k)
		_press_frame(k))


static func jar() -> ArrayMesh:
	return _cached("jar", func(k: MeshKit) -> void:
		_turned(k, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.150], [0.025, 0.172], [0.150, 0.182], [0.270, 0.165], [0.300, 0.140], [0.312, 0.140]], Color("e8f8fb"), 24))


## Juice as high as it stands: 0 to 1.
static func juice(id: String, full: float) -> ArrayMesh:
	var step := roundi(full * 20.0)
	return _cached("juice %s %d" % [id, step], func(k: MeshKit) -> void:
		var c := MeshKit.glow(ScoopData.juice_color(id), 0.22)          # the sun shines through it
		var h := JAR_HIGH * maxf(step / 20.0, 0.04)
		var wide := func(y: float) -> float: return lerpf(0.140, 0.166, smoothstep(0.0, 0.10, y)) - 0.018 * smoothstep(0.17, 0.27, y)
		var rows: Array = [[0.0, 0.0], [0.0, 0.132]]
		for i in 5:
			var y := h * (i + 1) / 5.0
			rows.append([y, wide.call(y)])
		_turned(k, Vector3.ZERO, rows, c, 22)
		_turned(k, Vector3.ZERO, [[h, wide.call(h)], [h + 0.004, 0.0]], c.lightened(0.22), 22)
		for i in 5:
			k.blob(Vector3(cos(i * 2.4) * 0.09, h + 0.004, sin(i * 2.4) * 0.09), Vector3(0.013, 0.006, 0.013), c.lightened(0.5), 4, 7))


## What's left in a tub: a soft heap with a swirl on it.
static func heap(id: String, n: int) -> ArrayMesh:
	return _cached("heap %s %d" % [id, n], func(k: MeshKit) -> void:
		var c := ScoopData.ice_color(id)
		var much := clampf(float(n) / ScoopData.TUB, 0.0, 1.0)
		var h := lerpf(0.018, 0.115, much)
		var base := lerpf(0.045, 0.070, much)
		k.blob(Vector3(0, base, 0), Vector3(0.158, h, 0.158), c, 9, 20)
		for i in 9:
			var t := i / 8.0
			var a := t * TAU * 1.35
			var r := 0.105 * (1.0 - t * 0.88)
			k.blob(Vector3(cos(a) * r, base + h * (0.70 + 0.45 * t), sin(a) * r), Vector3(0.052 - 0.018 * t, 0.026 + 0.6 * h * 0.12, 0.052 - 0.018 * t), c.lightened(0.05 * (i % 2)), 6, 10)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		for i in 12:
			var a := rng.randf() * TAU
			var r := rng.randf_range(0.03, 0.125)
			var y := base + h * sqrt(maxf(0.0, 1.0 - (r / 0.160) ** 2)) * (1.12 if r < 0.08 else 1.0)
			k.blob(Vector3(cos(a) * r, y + 0.004, sin(a) * r), Vector3(0.012, 0.008, 0.010), ScoopData.bits_color(id), 4, 6))


## The copper plate over a candle, only there in winter.
static func warmer() -> ArrayMesh:
	return _cached("warmer", func(k: MeshKit) -> void:
		_turned(k, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.120], [0.018, 0.128], [0.050, 0.110], [0.050, 0.0]], COPPER.darkened(0.08), 20)
		for i in 5:
			var a := TAU * i / 5.0
			k.rod(Vector3(cos(a) * 0.105, 0.03, sin(a) * 0.105), Vector3(cos(a) * 0.125, 0.155, sin(a) * 0.125), 0.010, 0.010, 7, COPPER)
		_turned(k, Vector3.ZERO, [[0.150, 0.0], [0.150, 0.145], [0.162, 0.158], [0.176, 0.150], [0.170, 0.0]], COPPER.lightened(0.05), 24)
		k.rod(Vector3(0, 0.05, 0), Vector3(0, 0.080, 0), 0.040, 0.036, 12, CREAM)
		k.blob(Vector3(0, 0.103, 0), Vector3(0.014, 0.026, 0.014), MeshKit.glow(Color("ffc25a"), 1.0), 6, 8))


## In the other seasons a paper windmill stands there.
static func windmill_foot() -> ArrayMesh:
	return _cached("windmill_foot", func(k: MeshKit) -> void:
		_turned(k, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.062], [0.02, 0.075], [0.09, 0.070], [0.115, 0.052], [0.115, 0.0]], MINT, 16)
		k.rod(Vector3(0, 0.10, 0), Vector3(0, 0.375, 0), 0.0095, 0.0085, 7, WOOD))


static func windmill() -> ArrayMesh:
	return _cached("windmill", func(k: MeshKit) -> void:
		for i in 6:
			var turn := Basis(Vector3.BACK, TAU * i / 6.0)
			var c: Color = [CORAL, CREAM, GOLD][i % 3]
			var tip := turn * Vector3(0.0, 0.135, 0.0)
			var side := turn * Vector3(0.080, 0.092, 0.0)
			var fold := turn * Vector3(0.030, 0.040, 0.034)
			k.fin(Vector3.ZERO, tip, side, c)
			k.fin(side, fold, Vector3.ZERO, c.darkened(0.08))
		k.blob(Vector3(0, 0, 0.022), Vector3.ONE * 0.017, GOLD, 5, 8), false)


# ------------------------------------------------------------------ the awning

static func _shade(a: float, t: float) -> Vector3:
	# Round on top, and between two struts the edge hangs a little.
	var y := lerpf(PEAK, EDGE, t) + 0.115 * sin(PI * t)
	return Vector3(cos(a) * SHADE * t, y - 0.018 * t * absf(sin(a * 2.0)), sin(a) * SHADE * t)


static func _loose(c: Color, much: float) -> Color:
	return Color(c, 1.0 - much)


static func _cloth(k: MeshKit) -> void:
	var rows := 6
	var fine := 2
	for g in GORES:
		var c := CREAM if g % 2 else CORAL
		for f in fine:
			var a := TAU * (g + float(f) / fine) / GORES
			var b := TAU * (g + float(f + 1) / fine) / GORES
			for i in rows:
				var t0 := 0.03 + 0.97 * i / rows
				var t1 := 0.03 + 0.97 * (i + 1) / rows
				var p: Array = [_shade(a, t0), _shade(b, t0), _shade(b, t1), _shade(a, t1)]
				k.quad_out(p[0], p[1], p[2], p[3], _loose(c, 0.10 * t1), Vector3.ZERO)
				var low := Vector3.DOWN * 0.016
				k.quad_out(p[0] + low, p[1] + low, p[2] + low, p[3] + low, _loose(c.darkened(0.12), 0.10 * t1), Vector3(0, 9, 0))
		var from := _shade(TAU * g / GORES, 1.0)
		var to := _shade(TAU * (g + 1) / GORES, 1.0)
		_tongue(k, from, to, c)
		k.rod(from, to, 0.017, 0.017, 7, CREAM, false)


## One round tongue of cloth at the edge.
static func _tongue(k: MeshKit, a: Vector3, b: Vector3, c: Color) -> void:
	var mid := (a + b) * 0.5
	var out := (mid * Vector3(1, 0, 1)).normalized()
	var low: Array[Vector3] = [a]
	for i in 9:
		var t := PI * i / 8.0
		low.append(mid - (b - a) * 0.5 * cos(t) - Vector3.UP * (0.055 + 0.085 * sin(t)) + out * 0.022 * sin(t))
	low.append(b)
	for i in low.size() - 1:
		var loose := 0.55 * sin(PI * (i + 0.5) / (low.size() - 1))
		k.fin(mid, low[i], low[i + 1], _loose(c, loose))


static func cloth() -> ArrayMesh:
	return _cached("cloth", func(k: MeshKit) -> void: _cloth(k), false)


## A wooden cone that hangs in the wind over the place where you order.
static func _hanging(k: MeshKit) -> void:
	var at := Vector3(0, 1.735, SHADE - 0.20)
	for x: float in [-0.045, 0.045]:
		k.rod(at + Vector3(x, 0.19, 0), Vector3(x * 0.6, EDGE + 0.05, at.z), 0.005, 0.005, 5, BARK)
	_waffle(k, at + Vector3(0, -0.20, 0), 0.24, 0.088, 0.013)
	k.blob(at + Vector3(0, 0.085, 0), Vector3(0.104, 0.085, 0.104), Color("f6a6bd"), 9, 14)
	k.blob(at + Vector3(0, 0.170, 0), Vector3(0.076, 0.060, 0.076), CREAM, 8, 12)
	k.blob(at + Vector3(0, 0.228, 0), Vector3.ONE * 0.026, Color("d8485e"), 6, 9)


static func hanging() -> ArrayMesh:
	return _cached("hanging", func(k: MeshKit) -> void: _hanging(k))


# ------------------------------------------------------------------ treats, about one metre tall

static func treat(item: String) -> ArrayMesh:
	return _cached(item, func(k: MeshKit) -> void: _treat(k, item))


## Where a paw goes round it.
static func grip(item: String) -> Vector3:
	match ScoopData.kind_of(item):
		"juice":
			return Vector3(0.17, -0.22, 0.02)
		"warm":
			return Vector3(0.40, -0.08, 0.0)
	return Vector3(0.05, -0.36, 0.05)


static func _treat(k: MeshKit, item: String) -> void:
	var parts := ScoopData.parts(item)
	match ScoopData.kind_of(item):
		"juice":
			_tumbler(k, parts[0])
		"warm":
			_mug(k, parts[0])
		_:
			_cone(k, parts)


static func _cone(k: MeshKit, parts: PackedStringArray) -> void:
	_waffle(k, Vector3(0, -0.52, 0), 0.52, 0.205, 0.030)
	for i in parts.size():
		var c := ScoopData.ice_color(parts[i])
		var r := 0.245 if i == 0 else 0.215
		var at := Vector3(0.012 * i, 0.125 + 0.285 * i, 0.0)
		k.blob(at, Vector3(r, r * 0.93, r), c, 11, 18)
		# A soft frill where the scoop was pressed on, and one drip.
		for j in 11:
			var a := TAU * j / 11.0 + i
			var down := 0.030 if j % 3 else 0.055
			k.blob(at + Vector3(cos(a) * r * 0.93, -r * 0.44 - 0.3 * down, sin(a) * r * 0.93), Vector3(0.050, 0.030 + down * 0.7, 0.050), c.lightened(0.03 * (j % 2)), 6, 8)
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(parts[i]) + i
		for j in 16:
			var y := rng.randf_range(-0.15, 0.95)
			var a := TAU * j / 16.0 + rng.randf() * 0.3
			var out := sqrt(maxf(0.0, 1.0 - y * y))
			k.blob(at + Vector3(cos(a) * out, y * 0.93, sin(a) * out) * r * 1.0, Vector3(0.017, 0.014, 0.017), ScoopData.bits_color(parts[i]), 4, 6)


static func _tumbler(k: MeshKit, id: String) -> void:
	var c := ScoopData.juice_color(id)
	_turned(k, Vector3(0, -0.40, 0), [[0.0, 0.0], [0.0, 0.175], [0.03, 0.195], [0.075, 0.200]], GLASS.lightened(0.25), 20)
	_turned(k, Vector3(0, -0.40, 0), [[0.075, 0.200], [0.35, 0.226], [0.60, 0.247]], c, 20, func(_i: int, s: int) -> Color: return c.lerp(Color.WHITE, 0.42) if s in [2, 3, 12] else c)
	_turned(k, Vector3(0, -0.40, 0), [[0.60, 0.247], [0.70, 0.255], [0.715, 0.250], [0.705, 0.232], [0.615, 0.222]], GLASS.lightened(0.3), 20)
	_turned(k, Vector3(0, -0.40, 0), [[0.615, 0.226], [0.625, 0.0]], c.lightened(0.18), 20)
	# A straw with a bend, and a round slice on the rim.
	var foot := Vector3(-0.06, 0.12, 0.02)
	var bend := Vector3(-0.17, 0.50, 0.03)
	for i in 6:
		k.rod(foot.lerp(bend, i / 6.0), foot.lerp(bend, (i + 1) / 6.0), 0.026, 0.026, 8, CORAL if i % 2 else CREAM, i == 0)
	k.blob(bend, Vector3.ONE * 0.027, CORAL, 5, 8)
	k.rod(bend, bend + Vector3(-0.12, 0.045, 0), 0.026, 0.026, 8, CREAM)
	var turn := Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, PI * 0.5)
	var at := Vector3(0.20, 0.33, 0.06)
	var skin := ScoopData.bits_color(id)
	k.rod(at - turn.y * 0.020, at + turn.y * 0.020, 0.115, 0.115, 18, skin)
	for s: float in [-1.0, 1.0]:
		k.rod(at + turn.y * 0.021 * s, at + turn.y * 0.025 * s, 0.096, 0.094, 18, ScoopData.juice_color(id).lightened(0.35))


static func _mug(k: MeshKit, id: String) -> void:
	var c := ScoopData.juice_color(id)
	_turned(k, Vector3(0, -0.32, 0), [[0.0, 0.0], [0.0, 0.215], [0.04, 0.255], [0.20, 0.275], [0.44, 0.262], [0.485, 0.256], [0.490, 0.236], [0.42, 0.228]], CREAM, 22)
	_turned(k, Vector3(0, -0.32, 0), [[0.42, 0.234], [0.432, 0.0]], c, 22)
	# A knitted sleeve, so it doesn't burn anybody.
	for i in 4:
		k.hoop(Vector3(0, -0.215 + 0.066 * i, 0), 0.272 - 0.002 * absf(i - 1.5), 0.038, CORAL if i % 2 else Color("f7c9b4"), Basis.IDENTITY, 24, 7)
	Homely._path(k, [Vector3(0.24, 0.06, 0), Vector3(0.38, 0.05, 0), Vector3(0.41, -0.06, 0), Vector3(0.36, -0.16, 0), Vector3(0.25, -0.17, 0)], 0.036, CREAM)
	for i in 3:
		k.blob(Vector3(-0.06 + 0.07 * i, 0.112, 0.05 - 0.05 * (i % 2)), Vector3(0.022, 0.010, 0.022), c.lightened(0.45), 4, 7)


# ------------------------------------------------------------------ swim rings

## Fat, soft, and just wide enough for the belly in it. `belly` is how round that is.
static func ring(n: int, belly: float) -> ArrayMesh:
	var r := snappedf(belly + TUBE * 0.70, 0.01)
	var key := "ring %d %.2f" % [n, r]
	if _mesh.has(key):
		return _mesh[key]
	var s := Soft.new()
	var row: Array = RINGS[posmod(n, RINGS.size())]
	var main := Color(row[0])
	var other := Color(row[1])
	var steps := 32
	var around := 12
	var point := func(i: int, j: int) -> Vector3:
		var a := TAU * i / steps
		var b := TAU * j / around
		return Vector3(cos(a) * (r + cos(b) * TUBE), sin(b) * TUBE * 0.92, sin(a) * (r + cos(b) * TUBE))
	var paint := func(i: int, j: int) -> Color:
		var top := sin(TAU * (j + 0.5) / around)
		match String(row[2]):
			"stripes": return other if (i / 4) % 2 else main
			"slice": return other if i % 4 == 0 and top > 0.1 or cos(TAU * (j + 0.5) / around) > 0.85 else main
			"melon": return main if top > 0.05 or cos(TAU * (j + 0.5) / around) < -0.2 else (CREAM if top > -0.3 else other)
		return main
	var v := PackedVector3Array()
	var norm := PackedVector3Array()
	var cols := PackedColorArray()
	for i in steps:
		for j in around:
			var c: Color = paint.call(i, j)
			var q: Array = [[i, j], [i + 1, j + 1], [i, j + 1], [i, j], [i + 1, j], [i + 1, j + 1]]
			for t: Array in q:
				var a: float = TAU * t[0] / steps
				var b: float = TAU * t[1] / around
				v.append(point.call(t[0], t[1]))
				norm.append(Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b)))
				cols.append(c)
	s.add([v, norm], Transform3D.IDENTITY, Color.WHITE)
	for i in cols.size():
		s.cols[i] = cols[i]
	match String(row[2]):
		"dots":
			for i in 14:
				var a := TAU * i / 14.0
				var b := 0.95 if i % 2 else 0.35
				s.ball(Vector3(cos(a) * (r + cos(b) * TUBE), sin(b) * TUBE * 0.92, sin(a) * (r + cos(b) * TUBE)), Vector3.ONE * 0.026, other, Basis.IDENTITY, 5)
		"stars":
			for i in 9:
				var a := TAU * i / 9.0
				var b := 0.95 if i % 2 else 0.6
				var out := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				s.star(Vector3(cos(a) * r, 0, sin(a) * r) + out * TUBE * 0.94, 0.046, other, Basis.looking_at(-out, Vector3.UP))
		"melon":
			for i in 16:
				var a := TAU * i / 16.0
				var b := 1.35 if i % 2 else 0.75
				s.ball(Vector3(cos(a) * (r + cos(b) * TUBE), sin(b) * TUBE * 0.92, sin(a) * (r + cos(b) * TUBE)), Vector3(0.012, 0.016, 0.012), Color("4a2b2b"), Basis.IDENTITY, 4)
	# The little valve you blow into.
	s.ball(Vector3(r * 0.55 + TUBE * 0.6, TUBE * 0.62, r * 0.83 + TUBE * 0.45), Vector3(0.020, 0.030, 0.020), CREAM, Basis.IDENTITY, 5)
	_mesh[key] = s.commit()
	return _mesh[key]


static func drop() -> ArrayMesh:
	return _cached("drop", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3(0.013, 0.021, 0.013), MeshKit.glow(Color("a9dcec"), 0.12), 5, 7))


## A ring of light round the part you look at.
static func mark(r: float) -> ArrayMesh:
	return _cached("mark %.2f" % r, func(k: MeshKit) -> void: k.hoop(Vector3.ZERO, r, 0.008, MeshKit.glow(Color("fff3c4"), 0.75), Basis.IDENTITY, 28, 5), false)


# ------------------------------------------------------------------ in the world

static var _awning: ShaderMaterial
static var _clear: StandardMaterial3D


static func awning_material() -> ShaderMaterial:
	if _awning == null:
		_awning = ShaderMaterial.new()
		_awning.shader = preload("res://shaders/awning.gdshader")
	return _awning


## Clear glass, so juice keeps its own colour behind it.
static func glass_material() -> StandardMaterial3D:
	if _clear == null:
		_clear = StandardMaterial3D.new()
		_clear.albedo_color = Color(1.0, 1.0, 1.0, 0.13)
		_clear.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_clear.roughness = 0.1
	return _clear


static func furnish(base: Base, p: Base.Piece, root: Node3D, solid: StaticBody3D) -> void:
	if p.kind != ScoopData.BAR:
		return
	ScoopData.tidy(p.data)
	base._mesh(root, body())
	var shade := base._mesh(root, cloth(), awning_material())
	shade.set_instance_shader_parameter("lit", 0.55)
	base._wind_mesh(p, base._mesh(root, hanging(), Scenery.moving(Scenery.Motion.HANG, EDGE + 0.04)))
	var glass := base._mesh(root, jar(), glass_material())
	glass.position = PRESS + Vector3.UP * 0.035
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Round enough to walk along: three boxes turned a little.
	for i in 3:
		base._block(solid, Vector3(0, TOP * 0.5, 0), Vector3(1.72, TOP, 0.94), Basis(Vector3.UP, PI * i / 3.0))
	base._block(solid, PRESS + Vector3.UP * 0.42, Vector3(0.38, 0.84, 0.42))
	base._block(solid, Vector3(0, 1.6, 0), Vector3(0.09, 1.4, 0.09))
