class_name GoodsLooks
extends RefCounted
## The shapes of goods and of the machines they're made with. Everything stands on its foot at the middle
## and looks towards +Z.

const CLAY := Color("c9745a")
const COPPER := Color("e07a48")
const COPPER_DARK := Color("a8552f")
const WOOD := Color("c79560")
const PALE := Color("e8c491")
const BARK := Color("8a5f40")
const CREAM := Color("fbeed2")
const CORAL := Color("ea7460")
const SOOT := Color("4a3a40")
const TWINE := Color("b98d58")

# The big pot: the kettle stands on the left, the jars on two steps on the right.
const POT_AT := Vector3(-0.50, 0, 0.0)
const RIM := 0.800
const WIDE := 0.47                  # inside, at the rim
const LOW := 0.56                   # where the jam stands with one fruit in it
const FULL := 0.765                 # and with three: a bit too full
const STEPS := [Vector3(0.36, 0.44, 0.33), Vector3(0.70, 0.44, 0.33), Vector3(1.04, 0.44, 0.33), Vector3(0.36, 0.64, -0.05), Vector3(0.70, 0.64, -0.05), Vector3(1.04, 0.64, -0.05)]
const JAR := 0.235                  # how tall a jar stands there

## The kettle's outside, [height, radius] from the clay up and round the lip.
const KETTLE := [[0.27, 0.30], [0.30, 0.44], [0.37, 0.545], [0.46, 0.605], [0.55, 0.622], [0.63, 0.602], [0.70, 0.555], [0.745, 0.525], [0.765, 0.530], [0.785, 0.545], [RIM + 0.006, 0.540], [RIM + 0.014, 0.518], [RIM + 0.006, 0.494]]

static var _mesh := {}
static var _copper: StandardMaterial3D


static func _cached(key: String, build_it: Callable, soft := true) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		if soft:
			k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


## How far out the kettle's side is at a height.
static func wall(y: float) -> float:
	for i in 9:
		if y <= float(KETTLE[i + 1][0]):
			return lerpf(KETTLE[i][1], KETTLE[i + 1][1], clampf(inverse_lerp(KETTLE[i][0], KETTLE[i + 1][0], y), 0.0, 1.0))
	return KETTLE[9][1]


# ------------------------------------------------------------------ pieces

static func build(k: MeshKit, kind: String) -> bool:
	if CompanyLooks.build(k, kind):
		return true
	match kind:
		Goods.POT:
			_kettle(k)
			_pot(k)
		Goods.BARREL:
			Pickles.tub(k)
			for i in Goods.BENCH:
				Pickles.open_at(k, Pickles.place(i))
		Goods.SIGN:
			_sign(k)
		_:
			return false
	k.soften()
	return true


## What stands in the world, without the parts that have a material of their own.
static func _body(k: MeshKit, kind: String) -> void:
	match kind:
		Goods.POT: _pot(k)
		Goods.BARREL: Pickles.tub(k)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	if Goods.GROWS.has(p.kind):
		CompanyLooks.furnish(base, p, root, body)
		return
	if p.kind == Goods.SIGN:
		KitchenLooks._round_shape(body, Vector3(0, 0.28, 0), 0.40, 0.56)
		base._block(body, Vector3(0, 0.98, -0.10), Vector3(1.0, 0.80, 0.12))
		var wobbles := Node3D.new()                  # one leg is too short
		root.add_child(wobbles)
		base._mesh(wobbles, Pieces.plain(p.kind))
		p.parts["wobbles"] = wobbles
		return
	base._mesh(root, _cached("body_" + p.kind, _body.bind(p.kind)))
	match p.kind:
		Goods.POT:
			base._mesh(root, kettle(), copper())
			KitchenLooks._round_shape(body, POT_AT + Vector3(0, 0.40, 0), 0.60, 0.80)
			base._block(body, Vector3(0.70, 0.22, 0.33), Vector3(1.06, 0.44, 0.38))
			base._block(body, Vector3(0.70, 0.32, -0.05), Vector3(1.06, 0.64, 0.40))
		Goods.BARREL:
			KitchenLooks._round_shape(body, Vector3(0, 0.24, 0), 0.68, 0.48)
			KitchenLooks._round_shape(body, Vector3(0, 0.60, 0), 0.62, 0.24)


## Where a thing on the bench of this machine stands.
static func place(kind: String, i: int) -> Vector3:
	if kind == Goods.BARREL:
		return Pickles.place(clampi(i, 0, Goods.BENCH - 1))
	return STEPS[clampi(i, 0, STEPS.size() - 1)]


## How tall one stands there.
static func tall(id: String) -> float:
	match str(Goods.read(id).get("good", "")):
		"pickles": return Pickles.JAR
		"candle": return 0.29
	return JAR


## The kettle has a shine of its own, so it's a mesh of its own.
static func kettle() -> ArrayMesh:
	return _cached("kettle", func(k: MeshKit) -> void: _kettle(k))


static func copper() -> StandardMaterial3D:
	if _copper == null:
		_copper = StandardMaterial3D.new()
		_copper.vertex_color_use_as_albedo = true
		_copper.vertex_color_is_srgb = true
		_copper.metallic = 0.62
		_copper.roughness = 0.36
	return _copper


static func _kettle(k: MeshKit) -> void:
	# The kettle: a fat copper belly with a rolled lip, sooty below where the fire licks it, bright inside.
	var rows: Array = KETTLE + [[0.765, 0.478], [0.70, 0.500], [0.60, 0.530], [0.50, 0.500], [0.42, 0.36], [0.395, 0.0]]
	ScoopLooks._turned(k, POT_AT, rows, COPPER, 44, func(row: int, _s: int) -> Color:
		if row >= KETTLE.size() - 1:
			return Color("f3bd90")
		return COPPER_DARK.darkened(0.30).lerp(COPPER, smoothstep(0.30, 0.50, float(KETTLE[row][0]))).lerp(COPPER.lightened(0.24), smoothstep(0.70, 0.80, float(KETTLE[row][0]))))
	for a: float in [0.62, 2.32]:
		# A stroke of light on a round belly.
		var stroke: Array[Vector3] = []
		for i in 9:
			var y := 0.46 + 0.026 * i
			stroke.append(POT_AT + Vector3(cos(a), 0, sin(a)) * (wall(y) + 0.002) + Vector3.UP * y)
		for i in 8:
			k.rod(stroke[i], stroke[i + 1], 0.016 * sin(PI * (i + 0.6) / 9.2), 0.016 * sin(PI * (i + 1.6) / 9.2), 8, Color("ffcfa0"))
	for s: float in [-1.0, 1.0]:
		var at := POT_AT + Vector3(s * (wall(0.64) + 0.052), 0.645, 0)
		Homely._hoop(k, at, 0.083, 0.027, COPPER_DARK, Basis(Vector3.UP, PI / 2) * Basis(Vector3.RIGHT, PI / 2), 18)
		k.blob(POT_AT + Vector3(s * wall(0.64), 0.70, 0), Vector3(0.024, 0.036, 0.036), COPPER_DARK, 6, 9)


static func _pot(k: MeshKit) -> void:
	# A fat ring of clay with a mouth for the fire.
	var turn := func(rows: Array, col: Color, sides := 34, paint := Callable()) -> void: ScoopLooks._turned(k, POT_AT, rows, col, sides, paint)
	turn.call([[0.0, 0.40], [0.0, 0.53], [0.04, 0.575], [0.13, 0.595], [0.22, 0.575], [0.285, 0.525], [0.31, 0.46], [0.31, 0.36]], CLAY)
	k.hoop(POT_AT + Vector3(0, 0.250, 0), 0.560, 0.030, CLAY.lightened(0.20), Basis.IDENTITY, 36, 8)
	for i in 16:
		var a := TAU * (i + 0.5) / 16.0
		var out := Vector3(cos(a), 0, sin(a))
		if out.z < 0.66:
			k.blob(POT_AT + out * 0.594 + Vector3.UP * 0.125, Vector3.ONE * 0.034, CLAY.lightened(0.32), 5, 8)
	var mouth := POT_AT + Vector3(0, 0.130, 0.545)
	k.blob(mouth, Vector3(0.225, 0.135, 0.09), Color("35222a"), 8, 18)
	Homely._hoop(k, mouth + Vector3(0, 0, 0.035), 0.205, 0.040, CLAY.darkened(0.14), Basis(Vector3.RIGHT, PI / 2) * Basis.from_scale(Vector3(1, 1, 0.64)), 26)
	for i in 5:
		var x := -0.12 + 0.06 * i
		k.blob(mouth + Vector3(x, -0.066 + 0.012 * (i % 2), 0.072), Vector3(0.040, 0.026, 0.026), [Color("f2743a"), Color("ff9a48"), Color("d9552f")][i % 3], 5, 9)
	k.rod(mouth + Vector3(-0.15, -0.070, 0.092), mouth + Vector3(0.14, -0.056, 0.104), 0.027, 0.024, 9, BARK)
	# Two steps for the jars, thick and round at the corners.
	for row: Array in [[Vector3(0.70, 0.405, 0.33), 0.40], [Vector3(0.70, 0.605, -0.05), 0.40]]:
		RoundLooks._board(k, row[0], Vector3(1.10, 0.07, row[1]), 0.13, 0.030, PALE)
	for x: float in [0.27, 1.13]:
		RoundLooks._leg(k, Vector3(x, 0.0, 0.42), Vector3(x, 0.38, 0.40), 0.052, WOOD)
		RoundLooks._leg(k, Vector3(x, 0.0, -0.15), Vector3(x, 0.58, -0.13), 0.052, WOOD)
	k.rod(Vector3(0.27, 0.16, 0.41), Vector3(1.13, 0.16, 0.41), 0.028, 0.028, 10, WOOD)
	k.rod(Vector3(0.27, 0.20, -0.14), Vector3(1.13, 0.20, -0.14), 0.028, 0.028, 10, WOOD)
	# A bent branch behind them with a string of paper on it, bare still.
	for x: float in [0.20, 1.20]:
		RoundLooks._leg(k, Vector3(x, 0.60, -0.20), Vector3(x + signf(x - 0.7) * 0.02, 1.22, -0.22), 0.034, BARK)
	var line: Array[Vector3] = []
	for i in 11:
		var t := i / 10.0
		line.append(Vector3(lerpf(0.19, 1.21, t), 1.19 - 0.10 * sin(PI * t), -0.215))
	Homely._path(k, line, 0.010, TWINE)
	for i in 5:
		var t := (i + 0.5) / 5.0
		var at := Vector3(lerpf(0.19, 1.21, t), 1.19 - 0.10 * sin(PI * t) - 0.075, -0.205)
		k.rod(at + Vector3(0, 0, -0.006), at + Vector3(0, 0, 0.006), 0.062, 0.062, 18, [CREAM, CORAL, CREAM, Color("f4c95d"), CREAM][i])
		k.box(at + Vector3(0, 0.068, 0.004), Vector3(0.020, 0.034, 0.018), WOOD)


# ------------------------------------------------------------------ the first sign, and crates

const CARD := Color("d8ae74")
const BOARD_AT := Vector3(0, 0.985, -0.085)
const LEAN := -0.13                  # the cardboard leans back a little
const ROUND := 0.235                 # the label on it


## A wobbly little table with a sign of cardboard on it.
static func _sign(k: MeshKit) -> void:
	var tilt := Basis(Vector3.BACK, 0.045)
	var top := Vector3(0, 0.535, 0)
	for i in 3:
		var a := [0.55, 2.55, 4.72][i] as float
		var foot := Vector3(cos(a) * 0.36, 0.0 if i > 0 else 0.052, sin(a) * 0.30)
		RoundLooks._leg(k, foot, top + tilt * Vector3(cos(a) * 0.22, -0.03, sin(a) * 0.18), 0.040, WOOD.darkened(0.06 * i))
	# What's under the short one: a flat stone and a folded letter.
	k.blob(Vector3(cos(0.55) * 0.36, 0.020, sin(0.55) * 0.30), Vector3(0.105, 0.024, 0.085), Color("9a9aa4"), 5, 12)
	k.box(Vector3(cos(0.55) * 0.36, 0.047, sin(0.55) * 0.30), Vector3(0.10, 0.012, 0.075), CREAM, Basis(Vector3.UP, 0.4))
	var rows := [[-0.030, 0.0], [-0.030, 0.40], [-0.012, 0.432], [0.012, 0.432], [0.028, 0.405], [0.028, 0.0]]
	for i in rows.size() - 1:
		for s in 30:
			var a := TAU * s / 30.0
			var b := TAU * (s + 1) / 30.0
			var at := func(r: Array, x: float) -> Vector3: return top + tilt * Vector3(cos(x) * r[1], r[0], sin(x) * r[1] * 0.82)
			k.quad_out(at.call(rows[i], a), at.call(rows[i], b), at.call(rows[i + 1], b), at.call(rows[i + 1], a), PALE if i > 1 else WOOD, top + tilt * Vector3(0, 0, 0))
	# The cardboard: cut out by paw, two layers with waves between them, held by a stick behind.
	var lean := Basis(Vector3.RIGHT, LEAN)
	var edge: Array[Vector2] = []
	for i in 44:
		var a := TAU * i / 44.0
		var c := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.42), signf(sin(a)) * pow(absf(sin(a)), 0.42))
		edge.append(c * Vector2(0.52, 0.415) * (1.0 + 0.012 * sin(i * 2.7) + 0.009 * sin(i * 5.1)))
	for side: float in [1.0, -1.0]:
		for i in edge.size():
			var a := edge[i]
			var b := edge[(i + 1) % edge.size()]
			k.tri_out(BOARD_AT + lean * Vector3(0, 0, side * 0.016), BOARD_AT + lean * Vector3(a.x, a.y, side * 0.016), BOARD_AT + lean * Vector3(b.x, b.y, side * 0.016), CARD if side > 0.0 else CARD.darkened(0.13), BOARD_AT)
	for i in edge.size():
		var a := edge[i]
		var b := edge[(i + 1) % edge.size()]
		k.quad_out(BOARD_AT + lean * Vector3(a.x, a.y, 0.016), BOARD_AT + lean * Vector3(b.x, b.y, 0.016), BOARD_AT + lean * Vector3(b.x, b.y, -0.016), BOARD_AT + lean * Vector3(a.x, a.y, -0.016), CARD.lightened(0.16) if i % 2 else CARD.darkened(0.20), BOARD_AT)
	k.rod(Vector3(0.12, 0.555, -0.26), BOARD_AT + lean * Vector3(0.10, 0.10, -0.02), 0.020, 0.018, 9, BARK)
	k.rod(Vector3(-0.12, 0.555, -0.26), BOARD_AT + lean * Vector3(-0.10, 0.10, -0.02), 0.020, 0.018, 9, BARK)
	# Two strips of tape, and a pencil that was left lying there.
	for s: float in [-1.0, 1.0]:
		k.box(BOARD_AT + lean * Vector3(s * 0.44, 0.33, 0.018), Vector3(0.15, 0.052, 0.006), Color("f7e8b6"), lean * Basis(Vector3.BACK, s * -0.7))
	var pencil := Vector3(0.20, 0.578, 0.20)
	k.rod(pencil, pencil + Vector3(0.115, 0.006, 0.030), 0.011, 0.011, 7, Color("f4c237"))
	k.rod(pencil, pencil + Vector3(-0.028, 0, -0.007), 0.011, 0.002, 7, Color("f3d6a4"))


## The company's label on the cardboard, or a question mark on bare paper.
static func board_label(dots: PackedByteArray) -> ArrayMesh:
	var k := MeshKit.new()
	var lean := Basis(Vector3.RIGHT, LEAN)
	GoodsLabel.lay(k, dots, func(u: float, v: float, lift: float) -> Vector3: return BOARD_AT + lean * Vector3(u * ROUND, 0.115 + v * ROUND, 0.024 + lift * 0.6), BOARD_AT + lean * Vector3(0, 0.1, -0.5))
	return k.commit()


const IN_CRATE := 0.185              # how wide a jar in a crate is
const GAP := 0.012


static func crate_size(size: Array) -> Vector3:
	return Vector3(size[0] * (IN_CRATE + GAP) + 0.10, size[2] * (IN_CRATE + 0.030) + 0.055, size[1] * (IN_CRATE + GAP) + 0.10)


## Where the i-th thing of n stands in it, from the bottom up, from the left at the back.
static func in_crate(size: Array, i: int, n: int) -> Vector3:
	var each: int = size[0] * size[1]
	var full := maxi(1, size[2] * each)
	i = int(float(i) * maxf(1.0, 1.0) * minf(1.0, float(full) / maxf(1.0, n)))
	var x: int = i % int(size[0])
	var z: int = (i / int(size[0])) % int(size[1])
	var y: int = mini(i / each, size[2] - 1)
	return Vector3((x - (size[0] - 1) * 0.5) * (IN_CRATE + GAP), 0.045 + y * (IN_CRATE + 0.030), (z - (size[1] - 1) * 0.5) * (IN_CRATE + GAP))


static func crate_words(size: Array) -> Vector3:
	var s := crate_size(size)
	return Vector3(s.x * 0.5 - 0.215 if size[2] == 1 else 0.0, s.y * 0.5 if size[2] == 1 else 0.120, s.z * 0.5 + 0.0245)


## Soft slats with gaps between them, and straw inside.
static func crate(size: Array) -> ArrayMesh:
	return _cached("crate%s" % str(size), func(k: MeshKit) -> void:
		var s := crate_size(size)
		RoundLooks._board(k, Vector3(0, 0.022, 0), Vector3(s.x, 0.040, s.z), 0.05, 0.016, WOOD)
		var slats: int = maxi(2, size[2] * 2)
		var tall := (s.y - 0.05) / slats
		for i in slats:
			var y := 0.045 + tall * (i + 0.5)
			var c := PALE if i % 2 else PALE.darkened(0.05)
			for side: float in [-1.0, 1.0]:
				Homely._soft(k, Vector3(0, y, side * (s.z * 0.5 - 0.012)), Vector3(s.x - 0.02, tall - 0.014, 0.026), 0.012, c)
				Homely._soft(k, Vector3(side * (s.x * 0.5 - 0.012), y, 0), Vector3(0.026, tall - 0.014, s.z - 0.02), 0.012, c)
		for x: float in [-1.0, 1.0]:
			for z: float in [-1.0, 1.0]:
				k.rod(Vector3(x * (s.x * 0.5 - 0.006), 0.02, z * (s.z * 0.5 - 0.006)), Vector3(x * (s.x * 0.5 - 0.006), s.y + 0.008, z * (s.z * 0.5 - 0.006)), 0.028, 0.028, 10, WOOD)
				k.blob(Vector3(x * (s.x * 0.5 - 0.006), s.y + 0.008, z * (s.z * 0.5 - 0.006)), Vector3(0.028, 0.014, 0.028), WOOD, 5, 10)
		var rng := RandomNumberGenerator.new()
		rng.seed = 5
		for i in 34:
			var at := Vector3(rng.randf_range(-0.5, 0.5) * (s.x - 0.12), 0.050, rng.randf_range(-0.5, 0.5) * (s.z - 0.12))
			var a := rng.randf() * TAU
			k.rod(at, at + Vector3(cos(a) * 0.05, 0.010, sin(a) * 0.05), 0.0045, 0.003, 4, Color("e8c868")))


static func crate_label(size: Array, dots: PackedByteArray) -> ArrayMesh:
	var s := crate_size(size)
	var k := MeshKit.new()
	var r := 0.095 if size[2] == 1 else 0.125
	var mid := Vector3(-s.x * 0.5 + r + 0.06, s.y * 0.5, s.z * 0.5) if size[2] == 1 else Vector3(0, s.y - r - 0.035, s.z * 0.5)
	GoodsLabel.lay(k, dots, func(u: float, v: float, lift: float) -> Vector3: return mid + Vector3(u * r, v * r, 0.010 + lift * 0.4), mid + Vector3(0, 0, -1))
	# Bare paper to write on: who gets it, and how many are in.
	RoundLooks._plaque(k, crate_words(size) - Vector3(0, 0, 0.0075), Vector3(0.33 if size[2] == 1 else 0.42, 0.165 if size[2] == 1 else 0.20, 0.010), 0.03, 0.003, CREAM)
	return k.commit()


static func crate_lid(size: Array, dots: PackedByteArray) -> ArrayMesh:
	var s := crate_size(size)
	var k := MeshKit.new()
	for i in 4:
		var z := (i - 1.5) * (s.z + 0.03) / 4.0
		Homely._soft(k, Vector3(0, 0.026, z), Vector3(s.x + 0.05, 0.034, (s.z + 0.03) / 4.0 - 0.010), 0.014, PALE if i % 2 else PALE.darkened(0.05))
	for x: float in [-1.0, 1.0]:
		Homely._soft(k, Vector3(x * s.x * 0.36, 0.050, 0), Vector3(0.060, 0.022, s.z), 0.010, WOOD)
	k.soften()
	var r := minf(s.x * 0.24, s.z * 0.38)
	GoodsLabel.lay(k, dots, func(u: float, v: float, lift: float) -> Vector3: return Vector3(-v * r * 0.0 + u * r, 0.047 + lift * 0.4, -v * r), Vector3(0, -1, 0))
	return k.commit()


# ------------------------------------------------------------------ parts that move

## The surface of what's cooking, one across. Its colour is given to the shader.
static func surface() -> ArrayMesh:
	return _cached("surface", func(k: MeshKit) -> void:
		var rings := [0.0, 0.22, 0.44, 0.66, 0.85, 1.0]
		for i in rings.size() - 1:
			for s in 32:
				var a := TAU * s / 32.0
				var b := TAU * (s + 1) / 32.0
				k.quad_out(Vector3(cos(a), 0, sin(a)) * rings[i], Vector3(cos(b), 0, sin(b)) * rings[i], Vector3(cos(b), 0, sin(b)) * rings[i + 1], Vector3(cos(a), 0, sin(a)) * rings[i + 1], Color.WHITE, Vector3.DOWN), false)


## What has run over the lip of a pot that's too full, white: the view gives it its colour. A sheet that
## hangs down in fat tongues, longer and shorter.
static func drips() -> ArrayMesh:
	return _cached("drips", func(k: MeshKit) -> void:
		var tongues := [[0.55, 0.13, 0.15], [1.02, 0.24, 0.13], [1.45, 0.10, 0.12], [1.90, 0.30, 0.14], [2.42, 0.15, 0.15], [4.15, 0.20, 0.15], [4.65, 0.11, 0.13]]
		var low := func(a: float) -> float:
			var best := 0.0
			for one: Array in tongues:
				var off := absf(wrapf(a - float(one[0]), -PI, PI)) / float(one[2])
				if off < 1.0:
					best = maxf(best, float(one[1]) * sqrt(1.0 - off * off))
				elif off < 2.4:
					best = maxf(best, 0.030 * (2.4 - off) / 1.4)
			return best
		var steps := 132
		var rows := 9
		for s in steps:
			var a0 := TAU * s / steps
			var a1 := TAU * (s + 1) / steps
			var d0: float = low.call(a0)
			var d1: float = low.call(a1)
			if d0 <= 0.004 and d1 <= 0.004:
				continue
			var line0: Array[Vector3] = []
			var line1: Array[Vector3] = []
			for row: Array in [[a0, d0, line0], [a1, d1, line1]]:
				var out := Vector3(cos(row[0]), 0, sin(row[0]))
				row[2].append(out * 0.470 + Vector3.UP * (RIM - 0.030))
				row[2].append(out * 0.505 + Vector3.UP * (RIM + 0.026))
				row[2].append(out * 0.548 + Vector3.UP * (RIM + 0.020))
				for i in rows + 1:
					var t := float(i) / rows
					var y: float = RIM + 0.004 - float(row[1]) * t
					# Fattest just above the end, like something that's about to fall.
					var thick := 0.026 * minf(1.0, float(row[1]) / 0.05) * (0.62 + 0.55 * smoothstep(0.35, 0.85, t)) * sqrt(maxf(0.0, 1.0 - pow(t, 7.0)))
					row[2].append(out * (maxf(wall(y), 0.545 if y > 0.77 else 0.0) + thick) + Vector3.UP * y)
			for i in line0.size() - 1:
				var mid := (line0[i] + line1[i + 1]) * 0.5
				k.quad_out(line0[i], line1[i], line1[i + 1], line0[i + 1], Color.WHITE, mid - Vector3(mid.x, 0.18, mid.z).normalized() * 0.1), true)


## A label by itself, one across, looking at +Z.
static func loose_label(dots: PackedByteArray) -> ArrayMesh:
	var k := MeshKit.new()
	GoodsLabel.lay(k, dots, func(u: float, v: float, lift: float) -> Vector3: return Vector3(u, v, 0.02 + lift * 2.0 + 0.10 * u * u), Vector3(0, 0, -4))
	k.rod(Vector3(0, 0, -0.01), Vector3(0, 0, 0.012), 0.98, 0.98, 28, Color("efe0bd"))
	return k.commit()


static func envelope() -> ArrayMesh:
	return _cached("envelope", func(k: MeshKit) -> void:
		k.box(Vector3.ZERO, Vector3(0.17, 0.010, 0.11), Color("fdf3d9"), Basis(Vector3.UP, 0.3))
		k.blob(Vector3(0, 0.006, 0), Vector3(0.018, 0.006, 0.018), Color("d9523f"), 5, 10))


static func ball() -> ArrayMesh:
	return _cached("ball", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3.ONE, Color.WHITE, 9, 16))


const SPOON := 1.0                   # from the middle of its bowl to the end


static func spoon() -> ArrayMesh:
	return _cached("spoon", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.02, 0), Vector3(0, SPOON - 0.02, 0), 0.019, 0.025, 12, WOOD)
		k.rod(Vector3(0, SPOON - 0.16, 0), Vector3(0, SPOON - 0.03, 0), 0.028, 0.031, 12, CORAL)
		k.blob(Vector3(0, SPOON - 0.03, 0), Vector3(0.032, 0.034, 0.032), CORAL, 7, 12)
		k.blob(Vector3(0, -0.045, 0), Vector3(0.082, 0.105, 0.036), WOOD.darkened(0.06), 9, 16))


# ------------------------------------------------------------------ goods

## Any of them as it is in a paw, in the pack, in a crate. `dots` is the label, none for a bare one.
static func item(id: String) -> ArrayMesh:
	var it := Goods.read(id)
	var k := MeshKit.new()
	if it.is_empty():
		k.blob(Vector3.ZERO, Vector3.ONE * 0.4, CREAM)
		return k.commit()
	_good(k, it, Companies.dots(it.company), true)
	return k.commit()


static func bare(id: String) -> ArrayMesh:
	var it := Goods.read(id)
	return _cached("bare:%s:%s:%s" % [it.get("good", ""), it.get("raw", ""), it.get("stars", 3) if it.get("good", "") == "candle" else 3], func(k: MeshKit) -> void: _good(k, it, PackedByteArray(), false), false)


static func _good(k: MeshKit, it: Dictionary, dots: PackedByteArray, label: bool) -> void:
	var raw := str(it.get("raw", ""))
	var c := Goods.color_of(raw)
	# Round the front of it: how far, how thick the thing is, how high the label sits and how big it is.
	var paper := [0.76, 0.402, -0.075, 0.285]
	match str(it.get("good", "")):
		"pickles":
			Pickles.jar(k, c, raw)
			paper = [0.56, 0.424, -0.110, 0.225]
		"candle":
			Candles.candle(k, int(it.stars))
			paper = [0.86, 0.268, -0.120, 0.215]
		_:
			_jar(k, c, raw)
	k.soften()
	if label:
		GoodsLabel.lay(k, dots, func(u: float, v: float, lift: float) -> Vector3:
			var a: float = u * paper[0]
			return Vector3(sin(a) * (paper[1] + lift), paper[2] + v * paper[3], cos(a) * (paper[1] + lift)), Vector3(0, paper[2], -0.4))


## A round jar as wide as it's high, filled to the shoulder, with a cloth cap tied down. One across, from
## -0.46 to 0.50.
static func _jar(k: MeshKit, c: Color, raw: String) -> void:
	var deep := c.darkened(0.10)
	var glass := c.lerp(Color("f4fbff"), 0.55)
	ScoopLooks._turned(k, Vector3.ZERO, [[-0.46, 0.0], [-0.46, 0.27], [-0.435, 0.345], [-0.37, 0.385], [-0.24, 0.396], [0.09, 0.396], [0.175, 0.375], [0.235, 0.325], [0.262, 0.27], [0.33, 0.268]], c, 30,
		func(row: int, _s: int) -> Color: return glass if row >= 6 or row <= 1 else (deep if row == 2 else c))
	# Bits of what's in it, against the glass.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(raw)
	for i in 13:
		var a := TAU * i / 13.0 + rng.randf_range(-0.16, 0.16)
		if cos(a - PI / 2) > 0.62:
			continue                     # the label goes there
		k.blob(Vector3(cos(a) * 0.372, rng.randf_range(-0.30, 0.10), sin(a) * 0.372), Vector3.ONE * rng.randf_range(0.040, 0.062), c.lightened(0.16) if i % 2 else c.darkened(0.16), 5, 8)
	# A stripe of light on both shoulders.
	for a: float in [0.35, 2.75]:
		var dir := Vector3(cos(a), 0, sin(a))
		k.rod(dir * 0.394 + Vector3.UP * -0.16, dir * 0.394 + Vector3.UP * 0.06, 0.017, 0.017, 7, c.lerp(Color.WHITE, 0.72))
	# The cap: checked cloth over the lid, gathered by a string, with a skirt that stands out.
	var cloth := func(row: int, s: int) -> Color: return CREAM if (s / 2 + row) % 2 else CORAL
	ScoopLooks._turned(k, Vector3.ZERO, [[0.335, 0.300], [0.415, 0.312], [0.462, 0.270], [0.485, 0.16], [0.492, 0.0]], CREAM, 32, cloth)
	k.hoop(Vector3(0, 0.345, 0), 0.300, 0.020, TWINE, Basis.IDENTITY, 30, 7)
	for s in 32:
		var a := TAU * s / 32.0
		var b := TAU * (s + 1) / 32.0
		var ra := 0.392 + 0.026 * cos(a * 8.0)
		var rb := 0.392 + 0.026 * cos(b * 8.0)
		var top_a := Vector3(cos(a) * 0.300, 0.340, sin(a) * 0.300)
		var top_b := Vector3(cos(b) * 0.300, 0.340, sin(b) * 0.300)
		var low_a := Vector3(cos(a) * ra, 0.262 + 0.012 * sin(a * 8.0), sin(a) * ra)
		var low_b := Vector3(cos(b) * rb, 0.262 + 0.012 * sin(b * 8.0), sin(b) * rb)
		var col: Color = CREAM if (s / 2) % 2 else CORAL
		k.tri_out(top_a, top_b, low_b, col, Vector3(0, 0.1, 0))
		k.tri_out(top_a, low_b, low_a, col, Vector3(0, 0.1, 0))
		k.tri_out(top_a, low_b, top_b, col.darkened(0.2), Vector3(0, 2.0, 0))
		k.tri_out(top_a, low_a, low_b, col.darkened(0.2), Vector3(0, 2.0, 0))
	# And a bow.
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.062, 0.345, 0.325), Vector3(0.058, 0.034, 0.022), TWINE.lightened(0.12), 6, 10)
		k.rod(Vector3(s * 0.012, 0.340, 0.330), Vector3(s * 0.050, 0.268, 0.405), 0.011, 0.008, 6, TWINE)
	k.blob(Vector3(0, 0.345, 0.332), Vector3.ONE * 0.026, TWINE, 6, 9)


## Everything that isn't a piece or a thing in a pack, for tests/facing.gd: which way it all looks.
static func shapes() -> Dictionary:
	var bare_ := GoodsLabel.blank()
	var out := {"the kettle": kettle(), "jam over its lip": drips(), "the big spoon": spoon(), "an envelope": envelope(), "a label": loose_label(bare_), "the label on the sign": board_label(bare_),
		"an open jar": Pickles.open_jar(), "candles on a stick": Candles.rake(6, 0.0, 0), "fat ones": Candles.rake(6, 1.0, 3), "its handle": Candles.handle()}
	for size: Array in [[3, 2, 1], [4, 3, 2]]:
		out["a crate"] = crate(size)
		out["its lid"] = crate_lid(size, bare_)
		out["its label"] = crate_label(size, bare_)
	for item_: String in [Goods.id("jam", "cherry", 3), Goods.id("pickles", "radish", 3), Goods.id("pickles", "carrot", 3), Goods.id("candle", "beeswax", 3), Goods.id("candle", "beeswax", 1)]:
		out[item_] = item(item_)
	return out
