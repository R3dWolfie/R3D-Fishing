class_name StockLooks
## How it looks: the little rods, a bucket that fills up, a leaf for the rain, the wanted board and
## the market boat with everything that lies on it. StockView puts them in the world.

const BAMBOO := Color("d9b36a")
const TWINE := Color("f4e6c4")
const CORAL := CafeLooks.CORAL
const WOOD := CafeLooks.WOOD
const HONEY := CafeLooks.HONEY
const BARK := CafeLooks.BARK
const CREAM := CafeLooks.CREAM
const COPPER := CafeLooks.COPPER
const CORK := Color("d3a06a")
const HULL := Color("3f8f8c")
const MUSTARD := Color("f0b84a")
const TIN := Color("9fb9bf")
const PINS := [Color("e8604f"), Color("f2b632"), Color("5fb0a5"), Color("7f8fd6")]

## The notes on the board, in the board's own space: middle of each.
const NOTES: Array[Vector3] = [Vector3(-0.268, 1.33, 0.075), Vector3(0.268, 1.35, 0.075), Vector3(-0.262, 0.845, 0.075), Vector3(0.272, 0.83, 0.075)]
const NOTE_TURN := [0.045, -0.055, -0.035, 0.06]
const NOTE_SIZE := Vector2(0.46, 0.43)

## The boat's own space: +X looks at the pier, Z is along the boat.
const FRONT := 0.80
const BACK := 0.33
const LOW := 1.00
const HIGH := 1.26
const GOODS: Array[Vector3] = [Vector3(FRONT, LOW, -0.92), Vector3(FRONT, LOW, 0.0), Vector3(FRONT, LOW, 0.92), Vector3(BACK, HIGH, -0.92), Vector3(BACK, HIGH, 0.92), Vector3(BACK, HIGH, -0.02)]
const SEAT := Vector3(-0.36, 0.98, 0.02)
const DRAFT := -0.10                # how deep the boat lies in the water
const LAMP := Vector3(0.10, 2.13, -1.52)
const BELL := Vector3(0.10, 2.10, 1.52)

static var _mesh := {}


static func _cached(key: String, build_it: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		_mesh[key] = k.commit()
	return _mesh[key]


## Pieces and things in the hand, asked for by CafeLooks.
static func build(k: MeshKit, kind: String) -> bool:
	if kind != StockData.BOARD:
		return false
	_board(k)
	return true


static func item(k: MeshKit, id: String) -> bool:
	match id:
		StockData.ROD:
			_rod_item(k, false)
		StockData.LONG_ROD:
			_rod_item(k, true)
		StockData.SPICE:
			_spice(k)
		_:
			return false
	return true


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, Pieces.plain(p.kind))
	base._block(body, Vector3(0, 1.08, 0.02), Vector3(1.26, 1.28, 0.16))
	base._block(body, Vector3(0, 0.25, 0), Vector3(1.0, 0.5, 0.30))


# ------------------------------------------------------------------ rods

## One of the parts a rod in somebody's paws is made of. It points along -Z.
static func rod_part(long: bool, i: int, length: float) -> ArrayMesh:
	return _cached("rod%s%d" % [long, i], func(k: MeshKit) -> void:
		var r := lerpf(0.036, 0.013, i / 4.0)
		var next := lerpf(0.036, 0.013, (i + 1) / 4.0) if i < 4 else 0.010
		var col := (Color("8a5a3c") if long else BAMBOO).lightened(0.05 * (i % 2))
		k.rod(Vector3(0, 0, 0.012), Vector3(0, 0, -length), r, next, 9, col)
		k.rod(Vector3(0, 0, -length * 0.06), Vector3(0, 0, -length * 0.16), r * 1.22, r * 1.18, 9, COPPER if long else BAMBOO.darkened(0.2))
		if i == 0:
			for n in 5:
				k.rod(Vector3(0, 0, 0.10 - n * 0.045), Vector3(0, 0, 0.075 - n * 0.045), 0.048, 0.048, 10, CORAL if n % 2 == 0 else TWINE)
			k.blob(Vector3(0, 0, 0.125), Vector3(0.052, 0.052, 0.035), BARK, 6, 10)
			if long:
				k.rod(Vector3(-0.03, -0.075, -0.13), Vector3(0.05, -0.075, -0.13), 0.062, 0.062, 14, COPPER)
				k.rod(Vector3(0.05, -0.075, -0.13), Vector3(0.075, -0.075, -0.13), 0.034, 0.030, 10, CafeLooks.GOLD)
				k.blob(Vector3(0.088, -0.04, -0.13), Vector3.ONE * 0.022, CORAL, 5, 8)
		elif i < 4:
			k.rod(Vector3(0, -r * 0.8, -length * 0.5), Vector3(0, -r * 0.8 - 0.026, -length * 0.5), 0.007, 0.007, 5, COPPER))


static func float_mesh() -> ArrayMesh:
	return _cached("float", func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0.0, 0), Vector3(0.085, 0.10, 0.085), CREAM, 8, 14)
		k.blob(Vector3(0, 0.035, 0), Vector3(0.0865, 0.075, 0.0865), Color("e8604f"), 7, 14)
		k.rod(Vector3(0, 0.08, 0), Vector3(0, 0.20, 0), 0.012, 0.008, 6, BARK)
		k.blob(Vector3(0, 0.205, 0), Vector3.ONE * 0.017, CafeLooks.GOLD, 5, 7))


static func _rod_item(k: MeshKit, long: bool) -> void:
	# Across the picture, bent a little, with the line wound round it and the float swinging.
	var from := Vector3(-0.44, -0.36, 0)
	var to := Vector3(0.46, 0.44, 0)
	var last := from
	var col := Color("8a5a3c") if long else BAMBOO
	for i in range(1, 9):
		var t := i / 8.0
		var at := from.lerp(to, t) + Vector3(0.05, -0.05, 0) * sin(PI * t) * 1.2
		k.rod(last, at, lerpf(0.040, 0.014, (i - 1) / 8.0), lerpf(0.040, 0.014, t), 9, col.lightened(0.05 * (i % 2)))
		if i % 2 == 0:
			k.blob(at, Vector3.ONE * lerpf(0.048, 0.022, t), COPPER if long else BAMBOO.darkened(0.2), 5, 9)
		last = at
	var way := (to - from).normalized()
	for n in 5:
		k.rod(from + way * (n * 0.045 - 0.02), from + way * (n * 0.045 + 0.01), 0.055, 0.055, 10, CORAL if n % 2 == 0 else TWINE)
	k.blob(from - way * 0.03, Vector3.ONE * 0.058, BARK, 6, 10)
	if long:
		var reel := from + way * 0.30 + Vector3(0.05, -0.07, 0)
		k.rod(reel - Vector3(0, 0, 0.05), reel + Vector3(0, 0, 0.06), 0.095, 0.095, 16, COPPER)
		k.rod(reel + Vector3(0, 0, 0.06), reel + Vector3(0, 0, 0.09), 0.055, 0.050, 12, CafeLooks.GOLD)
		k.blob(reel + Vector3(0.06, 0.02, 0.10), Vector3.ONE * 0.030, CORAL, 5, 9)
	Homely._path(k, [last, last + Vector3(0.0, -0.20, 0.02), last + Vector3(-0.05, -0.42, 0.03)], 0.007, TWINE)
	var bob := last + Vector3(-0.05, -0.50, 0.03)
	k.blob(bob, Vector3(0.082, 0.096, 0.082), CREAM, 8, 14)
	k.blob(bob + Vector3(0, 0.030, 0), Vector3(0.0835, 0.072, 0.0835), Color("e8604f"), 7, 14)


# ------------------------------------------------------------------ the bucket, the leaf, the lantern

## A chubby tin bucket. Its fish are put in one by one: bucket_fish().
static func bucket() -> ArrayMesh:
	return _cached("bucket", func(k: MeshKit) -> void:
		KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.001, 0.0), Vector2(0.135, 0.0), Vector2(0.155, 0.018), Vector2(0.196, 0.25), Vector2(0.205, 0.265), Vector2(0.192, 0.272), Vector2(0.180, 0.255), Vector2(0.150, 0.06), Vector2(0.001, 0.05)], TIN, 1.0, 22)
		Homely._hoop(k, Vector3(0, 0.268, 0), 0.198, 0.013, TIN.lightened(0.18), Basis.IDENTITY, 22)
		Homely._hoop(k, Vector3(0, 0.10, 0), 0.172, 0.009, CORAL, Basis.IDENTITY, 22)
		Homely._hoop(k, Vector3(0, 0.16, 0), 0.183, 0.009, CORAL, Basis.IDENTITY, 22)
		k.rod(Vector3(0, 0.200, 0), Vector3(0, 0.206, 0), 0.172, 0.174, 20, Color("8fd3df"))
		for s: float in [-1.0, 1.0]:
			k.blob(Vector3(s * 0.205, 0.245, 0), Vector3(0.018, 0.030, 0.026), COPPER, 5, 9))


static func bucket_handle() -> ArrayMesh:
	return _cached("handle", func(k: MeshKit) -> void:
		var points: Array[Vector3] = []
		for i in 11:
			var a := PI * i / 10.0
			points.append(Vector3(cos(a) * 0.205, sin(a) * 0.20, 0))
		Homely._path(k, points, 0.010, COPPER)
		k.rod(Vector3(-0.05, 0.202, 0), Vector3(0.05, 0.202, 0), 0.022, 0.022, 9, BARK))


## Tail up, head in the water: where the nth fish of a bucket sticks out.
static func in_bucket(n: int) -> Transform3D:
	var a := n * 2.3 + 0.4
	var turn := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, -PI * 0.5 + 0.30)
	return Transform3D(turn, Vector3(cos(a) * 0.055, 0.245 + 0.012 * (n % 2), sin(a) * 0.055))


## A leaf as big as an umbrella, for over the ears. It stands on its own stem behind the shoulders.
static func leaf() -> ArrayMesh:
	return _cached("leaf", func(k: MeshKit) -> void:
		var green := Color("74b45e")
		var top := Vector3(0, 1.33, -0.46)
		var rows: Array = []
		for i in 13:
			var t := i / 12.0
			var wide := pow(sin(PI * clampf(t * 0.94 + 0.05, 0.0, 1.0)), 0.62) * 0.60
			var row: Array[Vector3] = []
			for j in 13:
				var u := j / 6.0 - 1.0
				var dip := 0.20 * u * u + 0.26 * pow(absf(t - 0.42) * 1.7, 2.0)
				row.append(top + Vector3(u * wide, -dip + 0.018 * cos(u * 14.0), lerpf(0.66, -0.66, t)))
			rows.append(row)
		var skin := MeshKit.new()
		for i in 12:
			for j in 12:
				var tint := green.lightened(0.05 * (i % 2)) if j != 5 and j != 6 else green.lightened(0.15)
				skin.quad_out(rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j], tint, Vector3(0, -6.0, 0))
				var low := Vector3.DOWN * 0.014
				skin.quad_out(rows[i][j] + low, rows[i][j + 1] + low, rows[i + 1][j + 1] + low, rows[i + 1][j] + low, green.darkened(0.12), Vector3(0, 8.0, 0))
		skin.soften(1.0)
		k.verts.append_array(skin.verts)
		k.norms.append_array(skin.norms)
		k.cols.append_array(skin.cols)
		var rib: Array[Vector3] = []
		for i in 13:
			rib.append(rows[i][6] + Vector3.UP * 0.004)
		Homely._path(k, rib, 0.014, green.lightened(0.30))
		for i: int in [3, 5, 7, 9]:
			for s: float in [-1.0, 1.0]:
				k.rod(rows[i][6] + Vector3.UP * 0.004, rows[i + 1][6 + int(s) * 5] + Vector3.UP * 0.004, 0.009, 0.005, 5, green.lightened(0.24))
		Homely._path(k, [rows[0][6], top + Vector3(0, -0.24, 0.74), top + Vector3(0, -0.55, 0.68), top + Vector3(0, -0.92, 0.55), Vector3(0, 0.0, -0.02)], 0.024, green.darkened(0.14))
		for n in 6:
			var spot: Vector3 = rows[[2, 4, 5, 7, 9, 10][n]][[4, 9, 2, 10, 5, 8][n]]
			k.blob(spot + Vector3.UP * 0.012, Vector3(0.026, 0.016, 0.026), Color("d6f5fa"), 5, 9))


## A candle in a jar beside the bucket once the light goes.
static func lantern() -> ArrayMesh:
	return _cached("lantern", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.03, 0), 0.085, 0.080, 14, BARK)
		k.blob(Vector3(0, 0.115, 0), Vector3(0.078, 0.092, 0.078), MeshKit.glow(Color("ffd08a"), 0.85), 8, 14)
		k.rod(Vector3(0, 0.198, 0), Vector3(0, 0.222, 0), 0.056, 0.046, 12, COPPER)
		Homely._path(k, [Vector3(-0.045, 0.215, 0), Vector3(-0.035, 0.29, 0), Vector3(0.035, 0.29, 0), Vector3(0.045, 0.215, 0)], 0.007, COPPER))


# ------------------------------------------------------------------ the wanted board

static func _board(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.56, 0.055, 0.0), Vector3(0.115, 0.065, 0.185), BARK, 6, 13)
		k.rod(Vector3(s * 0.56, 0.05, 0), Vector3(s * 0.56, 1.80, 0), 0.050, 0.042, 11, WOOD)
		k.blob(Vector3(s * 0.56, 1.83, 0), Vector3.ONE * 0.060, HONEY, 7, 11)
	# Cork in a round wooden frame.
	CafeLooks._plank(k, Vector3(0, 1.08, 0.0), Vector3(1.20, 1.16, 0.10), 0.17, WOOD)
	CafeLooks._plank(k, Vector3(0, 1.08, 0.038), Vector3(1.08, 1.04, 0.05), 0.12, CORK)
	for i in 34:
		var a := i * 2.399
		var r := 0.088 * sqrt(i)
		var at := Vector3(cos(a) * r * 1.0, 1.08 + sin(a) * r * 0.92, 0.0625)
		if absf(at.x) < 0.50 and absf(at.y - 1.08) < 0.48:
			k.blob(at, Vector3(0.017 + 0.006 * (i % 3), 0.013, 0.003), CORK.darkened(0.13 if i % 2 else -0.0).lightened(0.0 if i % 2 else 0.12), 4, 7)
	# A plank for the word on it, a fish on a string on one side.
	CafeLooks._plank(k, Vector3(0, 1.735, 0.03), Vector3(0.80, 0.215, 0.07), 0.10, BARK)
	CafeLooks._plank(k, Vector3(0, 1.735, 0.058), Vector3(0.73, 0.155, 0.03), 0.075, CREAM)
	k.rod(Vector3(0.62, 1.70, 0.02), Vector3(0.62, 1.46, 0.03), 0.006, 0.006, 5, TWINE)
	k.rod(Vector3(0.56, 1.72, 0.0), Vector3(0.63, 1.70, 0.02), 0.010, 0.010, 6, COPPER)
	var fish := Vector3(0.62, 1.37, 0.03)
	k.blob(fish, Vector3(0.040, 0.092, 0.026), CafeLooks.MINT, 7, 12)
	k.blob(fish + Vector3(0.004, -0.02, 0.006), Vector3(0.030, 0.058, 0.024), CREAM, 6, 10)
	for s: float in [-1.0, 1.0]:
		k.blob(fish + Vector3(s * 0.024, 0.105, 0), Vector3(0.024, 0.034, 0.013), CafeLooks.MINT.darkened(0.12), 5, 8)
	k.blob(fish + Vector3(0.012, -0.050, 0.024), Vector3.ONE * 0.008, Color("3a2f3a"), 4, 7)
	# A ledge with a jar of pins.
	RoundLooks._board(k, Vector3(0, 0.485, 0.095), Vector3(1.04, 0.045, 0.16), 0.06, 0.018, HONEY)
	KitchenLooks.profile(k, Vector3(-0.40, 0.508, 0.10), [Vector2(0.001, 0), Vector2(0.040, 0.0), Vector2(0.046, 0.05), Vector2(0.040, 0.075), Vector2(0.034, 0.070), Vector2(0.001, 0.055)], Color("bfe3e6"), 1.0, 14)
	for i in 4:
		k.blob(Vector3(-0.40 + 0.022 * cos(i * 1.7), 0.578 + 0.006 * i, 0.10 + 0.022 * sin(i * 1.7)), Vector3.ONE * 0.015, PINS[i], 5, 8)


## One note, a bit of paper with a round pin. Pinned ones are pale yellow.
static func note(yours: bool, pin: int) -> ArrayMesh:
	return _cached("note%s%d" % [yours, pin], func(k: MeshKit) -> void:
		var paper := Color("fff6df") if not yours else Color("ffe9a0")
		RoundLooks._board(k, Vector3(0, 0, 0), Vector3(NOTE_SIZE.x, 0.012, NOTE_SIZE.y), 0.045, 0.005, paper, Basis(Vector3.RIGHT, PI * 0.5))
		k.blob(Vector3(0, NOTE_SIZE.y * 0.5 - 0.028, 0.022), Vector3.ONE * 0.024, PINS[pin % PINS.size()], 6, 11)
		k.rod(Vector3(-NOTE_SIZE.x * 0.38, -0.088, 0.008), Vector3(NOTE_SIZE.x * 0.38, -0.092, 0.008), 0.003, 0.003, 4, Color("e6cfa2")))


# ------------------------------------------------------------------ spice

static func _spice(k: MeshKit) -> void:
	# A round jar with a sunset in it, a cork and a bit of cloth.
	var bands := [Color("d9534a"), Color("ee7f45"), Color("f7ab48"), Color("ffd66b")]
	KitchenLooks.profile(k, Vector3(0, -0.34, 0), [Vector2(0.001, 0), Vector2(0.20, 0.0), Vector2(0.27, 0.05)], bands[0].darkened(0.1), 1.0, 22)
	for i in 4:
		var y := -0.29 + i * 0.105
		var low: float = [0.27, 0.315, 0.315, 0.27][i]
		var high: float = [0.315, 0.315, 0.27, 0.20][i]
		KitchenLooks.profile(k, Vector3(0, y, 0), [Vector2(low, 0), Vector2(high, 0.105)], bands[i], 1.0, 22)
	k.rod(Vector3(0, 0.12, 0), Vector3(0, 0.16, 0), 0.20, 0.19, 18, CREAM)
	k.rod(Vector3(0, 0.155, 0), Vector3(0, 0.285, 0), 0.165, 0.185, 16, CORK)
	Homely._hoop(k, Vector3(0, 0.145, 0), 0.20, 0.020, CORAL, Basis.IDENTITY, 20)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.055, 0.135, 0.215), Vector3(0.055, 0.032, 0.022), CORAL.lightened(0.1), 5, 9)
	k.blob(Vector3(0, -0.10, 0.300), Vector3(0.115, 0.105, 0.030), CREAM, 7, 16)
	k.blob(Vector3(0, -0.125, 0.325), Vector3(0.062, 0.062, 0.014), MeshKit.glow(Color("ffb347"), 0.35), 6, 14)
	for i in 5:
		var a := PI * (i + 0.5) / 5.0
		k.rod(Vector3(cos(a) * 0.072, -0.125 + sin(a) * 0.072, 0.327), Vector3(cos(a) * 0.092, -0.125 + sin(a) * 0.092, 0.324), 0.007, 0.006, 5, Color("ffb347"))


## What a pinch of it does to a plate: warm flakes all over the food, a few of them glowing.
static func pinch() -> ArrayMesh:
	return _cached("pinch", func(k: MeshKit) -> void:
		var cols := [Color("ff9a3c"), Color("ffd45e"), Color("ee6a45")]
		for i in 30:
			var a := i * 2.399
			var r := 0.026 * sqrt(i) + 0.012
			var tint: Color = cols[i % 3]
			k.blob(Vector3(cos(a) * r, 0.098 - r * 0.24 + 0.004 * (i % 4), sin(a) * r), Vector3(0.0092, 0.0056, 0.0078) * (1.0 + 0.4 * (i % 2)), MeshKit.glow(tint, 0.55 if i % 4 == 0 else 0.15), 4, 6))


# ------------------------------------------------------------------ the market boat

static func boat_pose(boat: Dictionary) -> Transform3D:
	var pose := NeighbourPose.read(boat.plan)
	var at: Vector3 = pose.at
	return Transform3D(Basis(-(boat.out as Vector3), Vector3.UP, boat.along), Vector3(at.x, DRAFT, at.z))


## Where a thing for sale is, out in the world. The waves only move it a hand's breadth.
static func good_at(boat: Dictionary, n: int) -> Vector3:
	return boat_pose(boat) * (GOODS[n] + Vector3(0, 0.12, 0))


static func seller_at(boat: Dictionary) -> Vector3:
	return boat_pose(boat) * (SEAT + Vector3(0, 0.95, 0))


## A chubby hull, a counter in two steps towards the pier, a seat, and an awning over it.
static func market_boat() -> ArrayMesh:
	return _cached("market_boat", func(k: MeshKit) -> void:
		var small := MeshKit.new()
		NeighbourLooks._boat(small)
		# Not the little boat's bench: only its hull and rim, bigger and rounder.
		for i in small.verts.size():
			var v := small.verts[i]
			var col: Color = small.cols[i]
			if absf(v.x) < 0.83 and v.y > 0.19 and v.y < 0.45 and absf(v.z) < 1.12 and Vector2(v.x / 0.89, v.z / 1.55).length() < 0.62:
				continue
			k.verts.append(Vector3(v.x * 1.36, v.y * 1.42 + 0.02, v.z * 1.50))
			k.norms.append(small.norms[i])
			k.cols.append(HULL.lightened(0.05 * (i / 6 % 3)) if col.r > col.g * 1.5 and col.r < 0.75 else col)
		# Planks to stand on, above where the sea would look in.
		for i in 15:
			var z := -1.82 + i * 0.26
			var wide := 0.99 * sqrt(maxf(0.0, 1.0 - ((absf(z) + 0.13) / 1.94) ** 2))
			if wide > 0.12:
				Homely._soft(k, Vector3(0, 0.42, z), Vector3(wide * 2.0, 0.05 + 0.006 * (i % 2), 0.275), 0.014, HONEY.darkened(0.10 + 0.05 * (i % 2)))
		# A painted wave along the hull.
		for i in 30:
			var a := TAU * i / 30.0
			k.blob(Vector3(cos(a) * 1.115, 0.42 + absf(sin(a)) * 0.20 + 0.022 * sin(i * 2.1), sin(a) * 2.14), Vector3(0.055, 0.042, 0.055), CREAM, 4, 8)
		# The counter: two rounded steps on fat legs.
		for z: float in [-1.22, 1.22]:
			for row: Vector2 in [Vector2(FRONT, LOW), Vector2(BACK, HIGH)]:
				# The front step rests on the rim, where the hull is still wide enough.
				k.rod(Vector3(row.x, 0.24 if row.x == BACK else 0.70, z * (0.62 if row.x == FRONT else 1.0)), Vector3(row.x, row.y - 0.06, z * (0.62 if row.x == FRONT else 1.0)), 0.048, 0.042, 9, BARK)
		RoundLooks._board(k, Vector3(FRONT, LOW - 0.055, 0), Vector3(0.52, 0.075, 2.62), 0.20, 0.032, HONEY)
		RoundLooks._board(k, Vector3(BACK, HIGH - 0.055, 0), Vector3(0.50, 0.075, 2.80), 0.20, 0.032, HONEY)
		# A cloth with scallops hangs down in front.
		for i in 11:
			var z := -1.15 + i * 0.23
			k.blob(Vector3(FRONT + 0.255, LOW - 0.095, z), Vector3(0.020, 0.105, 0.118), MUSTARD if i % 2 == 0 else CREAM, 7, 12)
		# A seat with a cushion.
		Homely._soft(k, Vector3(SEAT.x - 0.02, 0.60, 0.02), Vector3(0.62, 0.62, 0.78), 0.14, WOOD)
		k.blob(Vector3(SEAT.x - 0.02, 0.92, 0.02), Vector3(0.32, 0.075, 0.38), CORAL, 7, 16)
		# Four posts and a striped awning over the seat and a bit of the counter.
		for z: float in [-1.52, 1.52]:
			k.rod(Vector3(-0.86, 0.62, z * 0.86), Vector3(-0.86, 2.18, z * 0.90), 0.045, 0.038, 10, WOOD)
			k.rod(Vector3(0.10, 0.40, z), Vector3(0.10, 2.36, z), 0.045, 0.038, 10, WOOD)
			k.blob(Vector3(0.10, 2.39, z), Vector3.ONE * 0.060, CafeLooks.GOLD, 7, 11)
		k.rod(Vector3(0.10, 2.33, -1.52), Vector3(0.10, 2.33, 1.52), 0.032, 0.032, 9, WOOD)
		k.rod(Vector3(-0.86, 2.16, -1.38), Vector3(-0.86, 2.16, 1.38), 0.032, 0.032, 9, WOOD)
		var strips := 12
		for i in strips:
			var z0 := lerpf(-1.62, 1.62, float(i) / strips)
			var z1 := lerpf(-1.62, 1.62, float(i + 1) / strips)
			var col := MUSTARD if i % 2 == 0 else CREAM
			var last := Vector2(0.24, 2.36)
			for j in range(1, 9):
				var t := j / 8.0
				var next := Vector2(lerpf(0.24, -1.06, t), 2.36 + 0.17 * sin(PI * t) - 0.20 * t)
				var a := Vector3(last.x, last.y, z0)
				var b := Vector3(last.x, last.y, z1)
				var c := Vector3(next.x, next.y, z1)
				var d := Vector3(next.x, next.y, z0)
				k.quad_out(a, b, c, d, col, Vector3(-0.4, -4.0, 0))
				k.quad_out(a - Vector3.UP * 0.025, b - Vector3.UP * 0.025, c - Vector3.UP * 0.025, d - Vector3.UP * 0.025, col.darkened(0.14), Vector3(-0.4, 8.0, 0))
				last = next
			# The edge hangs in round scallops, on both sides.
			var mid := (z0 + z1) * 0.5
			k.blob(Vector3(0.245, 2.315, mid), Vector3(0.018, 0.085, 0.137), col, 7, 12)
			k.blob(Vector3(-1.065, 2.115, mid), Vector3(0.018, 0.085, 0.137), col, 7, 12)
		# The bell, a coil of rope, two oars laid along the side.
		k.rod(BELL + Vector3(0, 0.22, 0), BELL + Vector3(0, 0.10, 0), 0.008, 0.008, 5, BARK)
		CafeLooks.scallop(k, Vector3(0, 0.90, -2.42), 0.24, 0.036, CafeLooks.SHELL)
		for n in 3:
			Homely._hoop(k, Vector3(-0.30, 0.52 + n * 0.045, -1.42), 0.17 - 0.012 * n, 0.026, TWINE, Basis.IDENTITY, 18)
		k.rod(Vector3(-0.98, 0.88, -1.0), Vector3(-0.98, 0.86, 1.15), 0.030, 0.026, 8, WOOD.lightened(0.1))
		k.blob(Vector3(-0.98, 0.86, 1.42), Vector3(0.045, 0.10, 0.27), CREAM, 7, 12))


static func boat_bell() -> ArrayMesh:
	return _cached("boat_bell", func(k: MeshKit) -> void: CafeLooks._hand_bell(k, Vector3(0, -0.06, 0), 0.34))


static func boat_lamp() -> ArrayMesh:
	return _cached("boat_lamp", func(k: MeshKit) -> void:
		k.rod(Vector3(0, 0.20, 0), Vector3(0, 0.10, 0), 0.008, 0.008, 5, BARK)
		k.blob(Vector3(0, 0, 0), Vector3(0.105, 0.125, 0.105), MeshKit.glow(Color("ffcf87"), 0.75), 8, 14)
		k.rod(Vector3(0, 0.105, 0), Vector3(0, 0.135, 0), 0.060, 0.040, 11, COPPER)
		k.rod(Vector3(0, -0.105, 0), Vector3(0, -0.13, 0), 0.050, 0.030, 11, COPPER))


## What a thing for sale lies in: a woven basket, a crate, or a tray of ice for fish.
static func holder(kind: int) -> ArrayMesh:
	return _cached("holder%d" % kind, func(k: MeshKit) -> void: _holder(k, kind))


static func _holder(k: MeshKit, kind: int) -> void:
	match kind:
		0:
			for n in 4:
				Homely._hoop(k, Vector3(0, 0.022 + n * 0.034, 0), 0.165 + 0.012 * n, 0.022, Color("c98f52").lightened(0.08 * (n % 2)), Basis.IDENTITY, 20)
			for n in 14:
				var a := TAU * n / 14.0
				k.rod(Vector3(cos(a) * 0.170, 0.0, sin(a) * 0.170), Vector3(cos(a) * 0.216, 0.142, sin(a) * 0.216), 0.013, 0.013, 6, Color("a9713c"))
			k.rod(Vector3(0, 0.0, 0), Vector3(0, 0.055, 0), 0.165, 0.175, 18, Color("e6d6a4"))
		1:
			RoundLooks._board(k, Vector3(0, 0.03, 0), Vector3(0.42, 0.05, 0.40), 0.05, 0.02, WOOD)
			for s: float in [-1.0, 1.0]:
				for n in 2:
					Homely._soft(k, Vector3(s * 0.205, 0.065 + n * 0.062, 0), Vector3(0.030, 0.050, 0.42), 0.014, HONEY.darkened(0.05 * n))
					Homely._soft(k, Vector3(0, 0.065 + n * 0.062, s * 0.195), Vector3(0.42, 0.050, 0.030), 0.014, HONEY.darkened(0.05 * n))
			k.rod(Vector3(0, 0.03, 0), Vector3(0, 0.062, 0), 0.185, 0.185, 12, Color("e6d6a4"))
		2:
			Homely._soft(k, Vector3(0, 0.045, 0), Vector3(0.44, 0.09, 0.44), 0.036, TIN)
			for i in 26:
				var a := i * 2.399
				var r := 0.038 * sqrt(i)
				Homely._soft(k, Vector3(cos(a) * r, 0.098 + 0.008 * (i % 3), sin(a) * r), Vector3(0.066, 0.05, 0.06), 0.017, CafeLooks.ICE.lightened(0.05 * (i % 3)), Basis(Vector3(0.3, 1, 0.2).normalized(), i * 1.3))


## How the nth of several lies in there. `big` is about how wide one is.
static func lies(kind: int, n: int, many: int, big: float) -> Transform3D:
	if kind == 2:
		var x := (n - (many - 1) * 0.5) * 0.082
		return Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.10 * (n % 2)) * Basis(Vector3.BACK, PI * 0.5), Vector3(0.0, 0.150 + 0.006 * (n % 2), x))
	if n < 3 and many > 1 or many <= 3:
		var a := TAU * n / mini(many, 3) + 0.5
		var r := 0.085 if many > 1 else 0.0
		return Transform3D(Basis(Vector3.UP, a * 1.7) * Basis(Vector3.RIGHT, 0.12), Vector3(cos(a) * r, 0.060 + big * 0.46, sin(a) * r))
	var a := PI * (n - 3) + 0.3
	return Transform3D(Basis(Vector3.UP, a * 2.1 + 0.6), Vector3(cos(a) * 0.045 * (many - 4), 0.060 + big * 1.12, sin(a) * 0.045 * (many - 4)))


static func price_tag() -> ArrayMesh:
	return _cached("price_tag", func(k: MeshKit) -> void:
		RoundLooks._board(k, Vector3.ZERO, Vector3(0.20, 0.018, 0.115), 0.045, 0.007, CREAM, Basis(Vector3.RIGHT, PI * 0.5))
		k.blob(Vector3(0, 0.043, 0.012), Vector3.ONE * 0.010, COPPER, 5, 8))
