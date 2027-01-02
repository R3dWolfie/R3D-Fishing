class_name ElectricLooks
extends RefCounted
## The four machines: round enamel in warm colours, copper and brass. What moves is a node of its
## own, posed every frame from the piece's data by `move`, so everybody sees the same at any moment.

const CREAM := Color("ffe9c6")
const MINT := Color("8fc4b4")
const CORAL := Color("ee8f74")
const HONEY := Color("f2bd5c")
const TEAL := Color("5fa8a0")
const INK := Color("473541")
const IRON := Color("4a4b59")
const BRASS := Color("dba658")
const COPPER := Color("d98a5c")
const WOOD := Color("c08c61")
const OIL := Color("eeb23c")
const EMBER := Color("ff8a3c")

const PLATES := [Vector3(-0.45, 0.93, 0.08), Vector3(0.44, 0.93, 0.08)]
const RACK := Vector3(0, 0.325, 0.44)
const BASKET_UP := 1.10
const BASKET_DOWN := 0.905
const OIL_Y := 0.842
const CUP_AT := Vector3(0, 0.068, 0.055)
const CUP_SIZE := 0.40
const IRON_AT := Vector3(-0.12, 0.185, 0.0)
const JUG_AT := Vector3(0.235, 0.035, 0.02)
const LID_OPEN := -1.85

static var _mesh := {}
static var _mat: ShaderMaterial


static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/electric.gdshader")
	return _mat


static func _cached(key: String, build: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build.call(k)
		k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


## A machine whole, for its picture and for the one about to be put down.
static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		ElectricData.STOVE:
			_stove(k)
			for i in 2:
				_plate(k, PLATES[i])
			for i in 3:
				_knob(k, _knob_at(i))
			KitchenLooks._pan(k, KitchenLooks.PAN_FOOD - Vector3.UP * 0.031)
			KitchenLooks._pot(k, KitchenLooks.POT_FOOD - Vector3.UP * 0.226)
			_towel(k, TOWEL)
		ElectricData.FRYER:
			_fryer(k)
			_oil(k, Vector3(0, OIL_Y, 0))
			_basket(k, Vector3(0, BASKET_UP - 0.10, 0))
			_knob(k, FRY_KNOB)
		ElectricData.COFFEE:
			_coffee(k)
			_dome(k, DOME_AT, CREAM.lerp(MINT, 0.35))
			_needle(k, DIAL_AT)
			_lever(k, LEVER_AT)
			_milk_jug(k, MILK_AT)
			DrinkLooks.cup(k, CUP_AT, CUP_SIZE)
		ElectricData.IRON:
			_iron_stand(k)
			_half(k, IRON_AT, false)
			_half(k, IRON_AT, true)
			_iron_handle(k, IRON_AT)
			_batter_jug(k, JUG_AT)
		_:
			return BarLooks.build(k, kind)
	return true


# ------------------------------------------------------------------ the stove

const TOWEL := Vector3(0.345, 0.625, 0.68)


static func _knob_at(i: int) -> Vector3:
	return Vector3(-0.52 + 0.52 * i, 0.795, 0.598)


static func _stove(k: MeshKit) -> void:
	for x: float in [-0.66, 0.66]:
		for z: float in [-0.38, 0.38]:
			k.blob(Vector3(x, 0.080, z), Vector3(0.12, 0.085, 0.12), MINT.darkened(0.35), 7, 14)
	Homely._soft(k, Vector3(0, 0.505, -0.13), Vector3(1.76, 0.75, 0.88), 0.16, CREAM)
	# The front has a hole in it, for the oven.
	_frame(k, Vector3(0, 0.505, 0.435), Vector2(0.88, 0.372), Vector2(0.33, 0.18), 0.27, CREAM, Vector2(0, -0.085))
	RoundLooks._board(k, Vector3(0, 0.885, 0), Vector3(1.82, 0.085, 1.19), 0.26, 0.04, MINT)
	# A brow for the knobs.
	Homely._soft(k, Vector3(0, 0.795, 0.545), Vector3(1.40, 0.125, 0.09), 0.044, MINT.lightened(0.18))
	# The oven door, round at the corners, with a window you can see the bake through.
	var door := Vector3(0, 0.42, 0.585)
	_frame(k, door, Vector2(0.46, 0.245), Vector2(0.285, 0.15), 0.075, MINT)
	Homely._path(k, [door + Vector3(-0.41, 0.205, 0.03), door + Vector3(-0.40, 0.205, 0.095), door + Vector3(0.40, 0.205, 0.095), door + Vector3(0.41, 0.205, 0.03)], 0.022, BRASS)
	# The hollow behind it.
	_hollow(k, Vector3(0, 0.42, 0.560), Vector2(0.322, 0.172), 0.245, Color("5b3f3a"))
	for x in 7:
		k.rod(RACK + Vector3(-0.24 + x * 0.08, -0.006, -0.10), RACK + Vector3(-0.24 + x * 0.08, -0.006, 0.10), 0.006, 0.006, 5, IRON.lightened(0.2))
	# A back board that holds the recipe card.
	Homely._soft(k, Vector3(0, 1.155, -0.50), Vector3(1.42, 0.50, 0.11), 0.052, CREAM)
	Homely._soft(k, Vector3(0, 1.18, -0.437), Vector3(0.60, 0.40, 0.034), 0.016, WOOD, Basis(Vector3.RIGHT, -0.12))
	Homely._soft(k, Vector3(0, 1.18, -0.417), Vector3(0.537, 0.350, 0.028), 0.013, KitchenLooks.SALT, Basis(Vector3.RIGHT, -0.12))
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(s * 0.52, 1.17, -0.437), Vector3(0.10, 0.10, 0.02), HONEY, 6, 18)
		for i in 7:
			var a := TAU * i / 7.0
			k.blob(Vector3(s * 0.52 + cos(a) * 0.105, 1.17 + sin(a) * 0.105, -0.440), Vector3(0.044, 0.044, 0.014), CREAM.lightened(0.4), 4, 9)


## A round-cornered board with a round-cornered hole, standing up and looking at +Z.
static func _frame(k: MeshKit, at: Vector3, out: Vector2, hole: Vector2, deep: float, col: Color, shift := Vector2.ZERO) -> void:
	var rows: Array = []
	for row: Array in [[out - Vector2.ONE * 0.012, 0.10, -deep * 0.5], [out, 0.11, -deep * 0.2], [out, 0.11, deep * 0.25], [out - Vector2.ONE * 0.02, 0.10, deep * 0.5],
			[hole + Vector2.ONE * 0.02, 0.07, deep * 0.5], [hole, 0.055, deep * 0.3], [hole, 0.055, -deep * 0.5]]:
		var middle := at + Vector3(shift.x, shift.y, 0) * float(rows.size() > 3)
		rows.append(_ring(middle + Vector3.BACK * float(row[2]), row[0], row[1]))
	for j in rows.size() - 1:
		for i in rows[j].size():
			var n: int = (i + 1) % rows[j].size()
			var mid: Vector3 = (rows[j][i] + rows[j + 1][n]) * 0.5
			var hole_at := at + Vector3(shift.x, shift.y, 0)
			var inside := at + (mid - at) * Vector3(0.93, 0.93, 0.0) if j < 3 else hole_at + (mid - hole_at) * Vector3(1.12, 1.12, 0.0)
			k.quad_out(rows[j][i], rows[j][n], rows[j + 1][n], rows[j + 1][i], col if j != 3 else col.lightened(0.05), inside if j != 3 else mid - Vector3.BACK)


static func _ring(at: Vector3, half: Vector2, corner: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for c in 4:
		var mid: Vector2 = (half - Vector2.ONE * corner) * [Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1)][c]
		for i in 6:
			var a := PI * 0.5 * (c + i / 5.0)
			out.append(at + Vector3(mid.x + cos(a) * corner, mid.y + sin(a) * corner, 0))
	return out


## The inside of an oven, seen from +Z.
static func _hollow(k: MeshKit, at: Vector3, half: Vector2, deep: float, col: Color) -> void:
	var near := _ring(at, half, 0.06)
	var far := _ring(at + Vector3.FORWARD * deep, half * 0.96, 0.06)
	for i in near.size():
		var n := (i + 1) % near.size()
		var mid := (near[i] + far[n]) * 0.5
		k.quad_out(near[i], near[n], far[n], far[i], col, at + (mid - at) * Vector3(2.0, 2.0, 1.0))
		k.tri_out(at + Vector3.FORWARD * deep, far[i], far[n], col.darkened(0.2), at + Vector3.FORWARD * (deep + 1.0))


## A hot plate: a dark disc with rings in it that glow.
static func _plate(k: MeshKit, at: Vector3) -> void:
	KitchenLooks.profile(k, at, [Vector2(0.275, -0.012), Vector2(0.285, 0.004), Vector2(0.275, 0.014), Vector2(0.0, 0.016)], IRON, 1.0, 28)
	for i in 3:
		Homely._hoop(k, at + Vector3.UP * 0.014, 0.235 - i * 0.075, 0.011, MeshKit.glow(Color("c9502f"), 0.95), Basis.IDENTITY, 28)


## A round knob with a glowing ring, facing +Z.
static func _knob(k: MeshKit, at: Vector3) -> void:
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	Homely._hoop(k, at, 0.047, 0.011, MeshKit.glow(EMBER, 0.95), face, 18)
	k.rod(at - Vector3.BACK * 0.006, at + Vector3.BACK * 0.036, 0.040, 0.034, 18, CREAM.lightened(0.3))
	k.blob(at + Vector3.BACK * 0.036, Vector3(0.034, 0.034, 0.010), CREAM.lightened(0.3), 5, 16)
	Homely._soft(k, at + Vector3(0, 0.014, 0.047), Vector3(0.011, 0.034, 0.012), 0.005, CORAL)


static func _towel(k: MeshKit, at: Vector3) -> void:
	Homely._soft(k, at + Vector3(0, -0.10, 0.026), Vector3(0.105, 0.25, 0.018), 0.008, Color("f7dcc6"))
	Homely._soft(k, at + Vector3(0, -0.065, -0.026), Vector3(0.10, 0.17, 0.018), 0.008, Color("f7dcc6").darkened(0.07))
	Homely._soft(k, at + Vector3(0, 0.024, 0.0), Vector3(0.102, 0.018, 0.066), 0.008, Color("f7dcc6"))
	for y: float in [-0.155, -0.185]:
		Homely._soft(k, at + Vector3(0, y, 0.027), Vector3(0.110, 0.014, 0.022), 0.006, CORAL)


static func _oven_glow(k: MeshKit) -> void:
	Homely._soft(k, Vector3(0, 0, -0.085), Vector3(0.60, 0.31, 0.012), 0.005, MeshKit.glow(Color("a34a26"), 0.55))
	for y: float in [0.112, -0.118]:
		var last := Vector3(-0.25, y, 0)
		for i in 10:
			var next := Vector3(-0.25 + (i + 1) * 0.05, y, 0.045 * (1 if i % 2 else -1))
			k.rod(last, next, 0.008, 0.008, 6, MeshKit.glow(Color("d8552c"), 0.95))
			last = next


# ------------------------------------------------------------------ the fryer

const FRY_KNOB := Vector3(0.0, 0.60, 0.455)


static func _fryer(k: MeshKit) -> void:
	for i in 4:
		var a := TAU * (i + 0.5) / 4.0
		k.blob(Vector3(cos(a) * 0.29, 0.06, sin(a) * 0.29), Vector3(0.10, 0.075, 0.10), CORAL.darkened(0.35), 7, 13)
	BakeLooks._lathe(k, Vector3.ZERO, [Vector2(0.0, 0.10), Vector2(0.27, 0.10), Vector2(0.37, 0.15), Vector2(0.425, 0.28), Vector2(0.435, 0.48), Vector2(0.415, 0.70),
		Vector2(0.395, 0.83), Vector2(0.40, 0.90)], CORAL, 44)
	# A fat cream rim round the pan of oil.
	BakeLooks._lathe(k, Vector3.ZERO, [Vector2(0.40, 0.90), Vector2(0.432, 0.92), Vector2(0.442, 0.955), Vector2(0.425, 0.99), Vector2(0.385, 0.998), Vector2(0.342, 0.982), Vector2(0.325, 0.94),
		Vector2(0.315, 0.80), Vector2(0.24, 0.72), Vector2(0.0, 0.715)], CREAM, 44)
	Homely._hoop(k, Vector3.UP * 0.30, 0.428, 0.018, CREAM, Basis.IDENTITY, 44)
	# A plate for the knob.
	BakeLooks._lathe(k, Vector3(0, 0.60, 0), [Vector2(0.105, 0.38), Vector2(0.112, 0.428), Vector2(0.102, 0.447), Vector2(0.0, 0.449)], MINT, 28, 0.0, TAU, Basis(Vector3.RIGHT, PI * 0.5))
	# A stay at the back the basket hooks on.
	k.rod(Vector3(0, 0.90, -0.40), Vector3(0, 1.245, -0.415), 0.028, 0.024, 10, BRASS)
	k.blob(Vector3(0, 1.25, -0.415), Vector3.ONE * 0.034, BRASS, 6, 11)
	Homely._path(k, [Vector3(0, 1.215, -0.41), Vector3(0, 1.185, -0.262), Vector3(0, 1.186, -0.225), Vector3(0, 1.215, -0.212)], 0.012, BRASS)


static func _oil(k: MeshKit, at: Vector3) -> void:
	for i in 5:
		var r0 := 0.324 * i / 5.0
		var r1 := 0.324 * (i + 1) / 5.0
		for s in 44:
			var a := Vector3(cos(TAU * s / 44.0), 0, sin(TAU * s / 44.0))
			var b := Vector3(cos(TAU * (s + 1) / 44.0), 0, sin(TAU * (s + 1) / 44.0))
			k.quad_out(at + a * r0, at + b * r0, at + b * r1, at + a * r1, OIL.lightened(0.05 * (i % 2)), at - Vector3.UP)


## Round wire with a wooden handle towards you.
static func _basket(k: MeshKit, at: Vector3) -> void:
	var wire := Color("b9bcc4")
	for row: Array in [[0.245, 0.10, 0.013], [0.236, 0.03, 0.007], [0.222, -0.04, 0.007], [0.20, -0.09, 0.009]]:
		Homely._hoop(k, at + Vector3.UP * float(row[1]), row[0], row[2], wire, Basis.IDENTITY, 24)
	for i in 14:
		var a := TAU * i / 14.0
		var side := Vector3(cos(a), 0, sin(a))
		k.rod(at + side * 0.245 + Vector3.UP * 0.10, at + side * 0.20 + Vector3.DOWN * 0.09, 0.006, 0.006, 5, wire)
	for i in 5:
		var x := -0.14 + i * 0.07
		var z := sqrt(0.2 * 0.2 - x * x)
		k.rod(at + Vector3(x, -0.093, -z), at + Vector3(x, -0.093, z), 0.005, 0.005, 5, wire)
		k.rod(at + Vector3(-z, -0.099, x), at + Vector3(z, -0.099, x), 0.005, 0.005, 5, wire)
	Homely._path(k, [at + Vector3(0, 0.10, 0.245), at + Vector3(0, 0.145, 0.33), at + Vector3(0, 0.17, 0.42)], 0.014, wire)
	k.rod(at + Vector3(0, 0.165, 0.40), at + Vector3(0, 0.205, 0.60), 0.026, 0.031, 12, WOOD)
	k.blob(at + Vector3(0, 0.205, 0.60), Vector3.ONE * 0.032, WOOD, 7, 12)


## What lies in the basket: sticks, curls and lumps you can tell apart. Raw colours, the oil browns them.
static func _frying(k: MeshKit, food: Array) -> void:
	var sticks := food.count("potato")
	for j in 26 * mini(sticks, 1) + 12 * maxi(0, sticks - 1):
		var a := j * 2.399
		var r := 0.030 * sqrt(j % 26 + 0.4)
		var top := 0.062 * (1.0 - r / 0.16)
		ElectricFoodLooks.stick(k, Vector3(cos(a) * r, -0.074 + top * fposmod(j * 0.37, 1.0) + (0.03 if j >= 26 else 0.0), sin(a) * r), a * 1.7 + j, 0.082, Color("f7ecc6"), 0.12)
	var others: Array = food.filter(func(id: String) -> bool: return id != "potato")
	for i in others.size():
		var id: String = others[i]
		var lift := 0.030 * float(sticks > 0)
		if id.begins_with("catch:"):
			var turn := 0.5 + i * 1.2
			ElectricFoodLooks.fillet(k, Vector3(0.02 * i, -0.040 + lift + 0.052 * i, 0.03 * i), turn, 0.86, Color("f3dcb2"))
		elif id == "shrimp":
			for j in 6:
				var a := (j + 0.5 * i) * TAU / 5.0
				var r := 0.098 if j < 5 else 0.0
				ElectricFoodLooks.curl(k, Vector3(cos(a) * r, -0.052 + lift + 0.052 * i + (0.022 if j == 5 else 0.0), sin(a) * r), a, 1.10, Color("f6bfa8"))
		else:
			for j in 6:
				var a := (j + 0.5 * i) * TAU / 5.0
				var r := 0.092 if j < 5 else 0.0
				ElectricFoodLooks.lump(k, Vector3(cos(a) * r, -0.050 + lift + 0.058 * i + (0.025 if j == 5 else 0.0), sin(a) * r), a, 0.047, Color("f7e6bd").lerp(Cookbook.food_color(id), 0.45), j)


## Small bubbles all over the oil, each a moment after the last.
static func _bubbles(k: MeshKit) -> void:
	k.parts = true
	for i in 34:
		var a := i * 2.399
		var r := 0.050 * sqrt(i + 0.5)
		var at := Vector3(cos(a) * r, 0.004, sin(a) * r)
		k.away = at
		k.part = fposmod(i * 0.371, 1.0)
		var size := 0.011 + 0.0045 * (i % 3)
		k.blob(at, Vector3(size, size * 0.8, size), OIL.lightened(0.42), 5, 8)


# ------------------------------------------------------------------ the coffee machine

const DOME_AT := Vector3(-0.055, 0.492, -0.03)
const DIAL_AT := Vector3(-0.115, 0.408, 0.166)
const LAMP_AT := Vector3(0.115, 0.408, 0.158)
const LEVER_AT := Vector3(0.225, 0.42, 0.05)
const MILK_AT := Vector3(0.205, 0.062, 0.075)


static func _coffee(k: MeshKit) -> void:
	for x: float in [-0.19, 0.19]:
		for z: float in [-0.12, 0.12]:
			k.blob(Vector3(x, 0.012, z), Vector3(0.045, 0.016, 0.040), INK, 4, 9)
	RoundLooks._board(k, Vector3(0, 0.038, 0.0), Vector3(0.52, 0.052, 0.37), 0.10, 0.020, TEAL)
	# A grid for the drips, under the cup.
	Homely._soft(k, Vector3(0, 0.0625, 0.055), Vector3(0.25, 0.010, 0.20), 0.004, INK)
	for i in 5:
		k.rod(Vector3(-0.105, 0.069, -0.02 + i * 0.037), Vector3(0.105, 0.069, -0.02 + i * 0.037), 0.0045, 0.0045, 6, BRASS)
	Homely._soft(k, Vector3(0, 0.21, -0.115), Vector3(0.34, 0.34, 0.125), 0.055, TEAL)
	RoundLooks._board(k, Vector3(0, 0.408, -0.005), Vector3(0.43, 0.165, 0.315), 0.13, 0.055, CREAM)
	RoundLooks._board(k, Vector3(0, 0.332, -0.005), Vector3(0.395, 0.030, 0.28), 0.12, 0.012, COPPER)
	# The spout over the cup, and a pipe up the side.
	k.rod(Vector3(0, 0.335, 0.055), Vector3(0, 0.292, 0.055), 0.050, 0.043, 16, COPPER)
	for x: float in [-0.022, 0.022]:
		k.rod(Vector3(x, 0.295, 0.055), Vector3(x * 0.6, 0.262, 0.055), 0.012, 0.009, 8, BRASS)
	Homely._path(k, [Vector3(-0.19, 0.10, -0.10), Vector3(-0.235, 0.16, -0.09), Vector3(-0.235, 0.32, -0.06), Vector3(-0.20, 0.38, -0.05)], 0.014, COPPER)
	# A ring for the glass on top, the face of the dial, the ring of the lamp.
	Homely._hoop(k, DOME_AT, 0.117, 0.013, COPPER, Basis.IDENTITY, 26)
	k.blob(DIAL_AT - Vector3.BACK * 0.010, Vector3(0.047, 0.047, 0.013), CREAM.lightened(0.6), 6, 20)
	Homely._hoop(k, DIAL_AT - Vector3.BACK * 0.007, 0.046, 0.007, BRASS, Basis(Vector3.RIGHT, PI * 0.5), 20)
	for i in 5:
		var a := -0.9 + i * 0.45 + PI * 0.5
		k.blob(DIAL_AT + Vector3(cos(a) * 0.034, sin(a) * 0.034, 0.001), Vector3(0.004, 0.004, 0.003), INK, 3, 6)
	k.blob(LEVER_AT + Vector3(-0.012, 0, 0), Vector3(0.022, 0.030, 0.030), BRASS, 6, 12)


static func _dome(k: MeshKit, at: Vector3, col: Color) -> void:
	BakeLooks._lathe(k, at, [Vector2(0.112, 0.0), Vector2(0.117, 0.035), Vector2(0.110, 0.085), Vector2(0.085, 0.125), Vector2(0.045, 0.146), Vector2(0.0, 0.150)], col, 24)


## The knob of the glass, and its lid's rim.
static func _dome_top(k: MeshKit) -> void:
	k.blob(DOME_AT + Vector3.UP * 0.156, Vector3(0.024, 0.020, 0.024), COPPER, 6, 12)


static func _needle(k: MeshKit, at: Vector3) -> void:
	k.rod(at + Vector3(0, -0.006, 0.006), at + Vector3(0, 0.030, 0.006), 0.0045, 0.0022, 6, CORAL)
	k.blob(at + Vector3(0, 0, 0.007), Vector3(0.008, 0.008, 0.005), INK, 4, 9)


static func _lever(k: MeshKit, at: Vector3) -> void:
	k.rod(at, at + Vector3(0.015, 0.012, 0.115), 0.0095, 0.0085, 8, BRASS)
	k.blob(at + Vector3(0.017, 0.014, 0.130), Vector3.ONE * 0.024, CORAL, 7, 13)


static func _milk_jug(k: MeshKit, at: Vector3) -> void:
	BakeLooks._lathe(k, at, [Vector2(0.0, 0.0), Vector2(0.038, 0.0), Vector2(0.047, 0.012), Vector2(0.050, 0.035), Vector2(0.041, 0.065), Vector2(0.043, 0.082), Vector2(0.038, 0.082), Vector2(0.036, 0.066),
		Vector2(0.040, 0.034), Vector2(0.0, 0.012)], CREAM, 18)
	Homely._hoop(k, at + Vector3(0.050, 0.044, -0.004), 0.021, 0.006, CREAM, Basis(Vector3.RIGHT, PI * 0.5), 14)


static func _lamp(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.024, 0.024, 0.014), MeshKit.glow(EMBER, 0.95), 6, 14)


static func _bean_heap(k: MeshKit) -> void:
	for i in 46:
		var t := (i + 0.5) / 46.0
		var a := i * 2.399
		var r := 0.092 * sqrt(1.0 - t * 0.86)
		DrinkLooks.bean(k, Vector3(cos(a) * r * (1.0 if i % 2 else 0.6), 0.014 + 0.052 * t, sin(a) * r * (1.0 if i % 2 else 0.6)), a * 1.3, 0.015)


static func _stream(k: MeshKit) -> void:
	for x: float in [-0.012, 0.012]:
		k.rod(Vector3(x, 0, 0), Vector3(x * 0.7, -1.0, 0), 0.0055, 0.0045, 8, DrinkLooks.COFFEE.lightened(0.10))


static func _puddle(k: MeshKit) -> void:
	var brown := DrinkLooks.COFFEE.lightened(0.10)
	k.blob(Vector3(0, 0.017, 0), Vector3(0.108, 0.0045, 0.108), brown, 4, 24)
	for i in 3:
		var a := 0.9 + i * 0.7
		k.blob(Vector3(cos(a) * 0.148, 0.007 - 0.001 * i, sin(a) * 0.125), Vector3(0.014, 0.004, 0.011), brown, 4, 10)


# ------------------------------------------------------------------ the waffle iron

static func _iron_stand(k: MeshKit) -> void:
	RoundLooks._board(k, Vector3(0, 0.022, 0), Vector3(0.66, 0.040, 0.37), 0.13, 0.016, WOOD.lightened(0.10))
	for x: float in [-0.26, 0.26]:
		for z: float in [-0.12, 0.12]:
			k.blob(Vector3(x, 0.002, z), Vector3(0.045, 0.012, 0.040), INK, 4, 8)
	# Two posts it turns between, front and back.
	for z: float in [-0.166, 0.166]:
		k.rod(Vector3(IRON_AT.x, 0.03, z), Vector3(IRON_AT.x, IRON_AT.y - 0.03, z), 0.021, 0.016, 10, BRASS)
		Homely._hoop(k, Vector3(IRON_AT.x, IRON_AT.y, z), 0.026, 0.009, BRASS, Basis(Vector3.RIGHT, PI * 0.5), 16)
	Homely._hoop(k, JUG_AT + Vector3.UP * 0.008, 0.078, 0.008, BRASS, Basis.IDENTITY, 20)


## One half of the iron, dished, with the little squares on its inside.
static func _half(k: MeshKit, at: Vector3, top: bool) -> void:
	var s := 1.0 if top else -1.0
	var points := [Vector2(0.128, 0.016), Vector2(0.143, 0.018), Vector2(0.146, 0.030), Vector2(0.134, 0.050), Vector2(0.095, 0.064), Vector2(0.0, 0.068)]
	for j in points.size() - 1:
		for i in 28:
			var u := Vector3(cos(TAU * i / 28.0), 0, sin(TAU * i / 28.0))
			var v := Vector3(cos(TAU * (i + 1) / 28.0), 0, sin(TAU * (i + 1) / 28.0))
			var a: Vector2 = points[j]
			var b: Vector2 = points[j + 1]
			k.quad_out(at + u * a.x + Vector3.UP * a.y * s, at + v * a.x + Vector3.UP * a.y * s, at + v * b.x + Vector3.UP * b.y * s, at + u * b.x + Vector3.UP * b.y * s, HONEY if top else HONEY.darkened(0.06), at)
	for i in 28:
		var u := Vector3(cos(TAU * i / 28.0), 0, sin(TAU * i / 28.0)) * 0.128
		var v := Vector3(cos(TAU * (i + 1) / 28.0), 0, sin(TAU * (i + 1) / 28.0)) * 0.128
		k.tri_out(at + Vector3.UP * 0.0215 * s, at + u + Vector3.UP * 0.016 * s, at + v + Vector3.UP * 0.016 * s, IRON, at + Vector3.UP * s)
	for i in 5:
		for j in 5:
			var spot := Vector3(-0.092 + i * 0.046, 0, -0.092 + j * 0.046)
			if spot.length() < 0.112:
				Homely._soft(k, at + spot + Vector3.UP * 0.0185 * s, Vector3(0.027, 0.012, 0.027), 0.005, IRON.lightened(0.12))
	if top:
		for i in 3:
			var a := TAU * i / 3.0
			k.blob(at + Vector3(cos(a) * 0.055, 0.0655, sin(a) * 0.055), Vector3(0.018, 0.006, 0.018), CREAM, 4, 10)
		k.blob(at + Vector3.UP * 0.068, Vector3(0.022, 0.008, 0.022), CREAM, 5, 12)


static func _iron_handle(k: MeshKit, at: Vector3) -> void:
	k.rod(at + Vector3(0, 0, 0.14), at + Vector3(0, 0, 0.195), 0.012, 0.012, 8, BRASS)
	k.rod(at + Vector3(0, 0, 0.192), at + Vector3(0, 0, 0.285), 0.021, 0.025, 12, CORAL)
	k.blob(at + Vector3(0, 0, 0.285), Vector3.ONE * 0.0255, CORAL, 7, 12)
	k.rod(at + Vector3(0, 0, -0.14), at + Vector3(0, 0, -0.178), 0.012, 0.012, 8, BRASS)


static func _batter_jug(k: MeshKit, at: Vector3) -> void:
	BakeLooks._lathe(k, at, [Vector2(0.0, 0.0), Vector2(0.050, 0.0), Vector2(0.063, 0.014), Vector2(0.071, 0.052), Vector2(0.066, 0.095), Vector2(0.058, 0.125), Vector2(0.063, 0.146), Vector2(0.057, 0.148), Vector2(0.052, 0.125),
		Vector2(0.060, 0.094), Vector2(0.064, 0.052), Vector2(0.054, 0.020), Vector2(0.0, 0.016)], MINT, 22)
	Homely._hoop(k, at + Vector3(0.076, 0.082, 0), 0.032, 0.009, MINT.darkened(0.12), Basis(Vector3.RIGHT, PI * 0.5), 16)
	Homely._hoop(k, at + Vector3.UP * 0.052, 0.0715, 0.006, CREAM, Basis.IDENTITY, 22)
	k.blob(at + Vector3(-0.062, 0.141, 0), Vector3(0.020, 0.010, 0.020), MINT, 5, 10)


static func _batter(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.053, 0.006, 0.053), Color("f8e6b9"), 5, 18)


static func _flour_heap(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.050, 0.022, 0.050), Color("fdf8ec"), 6, 16)


static func _yolk(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.050, 0.006, 0.050), Color("fbf4e2"), 5, 16)
	k.blob(Vector3(0.008, 0.006, 0.005), Vector3(0.022, 0.014, 0.022), Color("f9b83c"), 6, 13)


# ------------------------------------------------------------------ in the world

static func _part(base: Base, root: Node3D, key: String, build: Callable, at := Vector3.ZERO, shadow := true) -> MeshInstance3D:
	var m := base._mesh(root, _cached(key, build), mat())
	m.position = at
	if not shadow:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m


static func _heat(m: MeshInstance3D, glow: float, brown := -1.0, ripple := 0.0, seed_ := 0.0) -> void:
	m.set_instance_shader_parameter("spark_heat", Vector4(glow, brown, ripple, seed_))


static func _steam(base: Base, root: Node3D, at: Vector3, size: float, id: int) -> MeshInstance3D:
	var m := base._mesh(root, KitchenLooks._cached("steam", KitchenLooks._vapour.bind(false)), KitchenLooks.steam_mat())
	m.position = at
	m.scale = Vector3.ONE * size
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.custom_aabb = AABB(Vector3(-0.41, 0.0, -0.37), Vector3(0.82, 0.71, 0.82))
	m.set_instance_shader_parameter("steam_pose", Vector4(id * 0.13, 10.0, 0.0, 1.0e9))
	m.set_instance_shader_parameter("steam_strength", 0.0)
	return m


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base.kitchen.electric[p.id] = p
	match p.kind:
		ElectricData.STOVE: _furnish_stove(base, p, root, body)
		ElectricData.FRYER: _furnish_fryer(base, p, root, body)
		ElectricData.COFFEE: _furnish_coffee(base, p, root, body)
		ElectricData.IRON: _furnish_iron(base, p, root, body)


static func _furnish_stove(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base.kitchen.stoves[p.id] = p
	base._mesh(root, _cached("stove_body", func(k: MeshKit) -> void:
		_stove(k)
		KitchenLooks._pan(k, KitchenLooks.PAN_FOOD - Vector3.UP * 0.031)
		KitchenLooks._pot(k, KitchenLooks.POT_FOOD - Vector3.UP * 0.226)))
	base._block(body, Vector3(0, 0.46, 0), Vector3(1.78, 0.92, 1.16))
	base._block(body, Vector3(0, 1.16, -0.50), Vector3(1.42, 0.50, 0.11))
	KitchenLooks._pick(base, p, root, "fire", Vector3(0, 0.80, 0.62), Vector3(1.40, 0.13, 0.12))
	KitchenLooks._pick(base, p, root, "bake", Vector3(0, 0.40, 0.62), Vector3(0.90, 0.54, 0.14))
	for lane: String in KitchenRules.lanes(p.kind):
		KitchenLooks._pick(base, p, root, lane, KitchenRules.lane_at(p.kind, lane), Vector3(0.65, 0.125, 0.61) if KitchenRules.is_pan(lane) else Vector3(0.59, 0.277, 0.56))
		var food := Node3D.new()
		food.position = KitchenLooks.food_at(p.kind, lane)
		root.add_child(food)
		p.parts[lane] = food
	KitchenLooks._pick(base, p, root, "card", Vector3(0, 1.19, -0.42), Vector3(0.58, 0.40, 0.09))
	p.parts.plates = PLATES.map(func(at: Vector3) -> MeshInstance3D: return _part(base, root, "stove_plate", _plate.bind(Vector3.ZERO), at))
	p.parts.knobs = range(3).map(func(i: int) -> MeshInstance3D: return _part(base, root, "stove_knob", _knob.bind(Vector3.ZERO), _knob_at(i)))
	p.parts.towel = _part(base, root, "stove_towel", _towel.bind(Vector3.ZERO), TOWEL)
	p.parts.coils = _part(base, root, "stove_coils", _oven_glow, Vector3(0, 0.42, 0.42), false)
	var pane := base._mesh(root, _cached("stove_pane", func(k: MeshKit) -> void: k.box(Vector3.ZERO, Vector3(0.62, 0.32, 0.008), Color.WHITE)), base._glass)
	pane.position = Vector3(0, 0.42, 0.600)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var inside := Node3D.new()
	inside.position = RACK
	root.add_child(inside)
	p.parts.inside = inside
	var label := Label3D.new()
	label.position = Vector3(0, 1.186, -0.398)
	label.rotation.x = -0.12
	label.font = UiKit.FONT
	label.pixel_size = 0.0019
	label.font_size = 28
	label.modulate = INK
	label.outline_size = 0
	label.width = 248
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(label)
	p.parts.card_text = label


static func _furnish_fryer(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, _cached("fryer_body", _fryer))
	KitchenLooks._round_shape(body, Vector3(0, 0.50, 0), 0.43, 1.0)
	KitchenLooks._pick(base, p, root, "fry", Vector3(0, 1.02, 0.05), Vector3(0.80, 0.44, 0.96))
	p.parts.oil = _part(base, root, "fryer_oil", _oil.bind(Vector3.ZERO), Vector3(0, OIL_Y, 0), false)
	p.parts.knob = _part(base, root, "stove_knob", _knob.bind(Vector3.ZERO), FRY_KNOB)
	var basket := Node3D.new()
	basket.position = Vector3(0, BASKET_DOWN if Electric.fry(p).down else BASKET_UP, 0)
	root.add_child(basket)
	base._mesh(basket, _cached("fryer_basket", _basket.bind(Vector3.ZERO)))
	var food := base._mesh(basket, null, mat())
	p.parts.basket = basket
	p.parts.food = food
	var bubbles := base._mesh(root, _cached("fryer_bubbles", _bubbles), KitchenLooks.move())
	bubbles.position = Vector3(0, OIL_Y - 0.002, 0)
	bubbles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubbles.set_instance_shader_parameter("cooking", Vector4(6, 0, 10.0, 1.0e9))
	bubbles.hide()
	p.parts.bubbles = bubbles
	p.parts.steam = _steam(base, root, Vector3(0, OIL_Y + 0.02, 0), 1.0, p.id)


static func _furnish_coffee(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, _cached("coffee_body", func(k: MeshKit) -> void:
		_coffee(k)
		_dome_top(k)))
	p.parts.jug = _part(base, root, "coffee_jug", _milk_jug.bind(Vector3.ZERO), MILK_AT)
	base._block(body, Vector3(0, 0.24, -0.04), Vector3(0.50, 0.48, 0.28))
	KitchenLooks._pick(base, p, root, "cup", Vector3(0, 0.32, 0.0), Vector3(0.56, 0.64, 0.42))
	var beans := base._mesh(root, _cached("coffee_beans_heap", _bean_heap))
	beans.position = DOME_AT + Vector3.UP * 0.004
	p.parts.beans = beans
	var glass := base._mesh(root, _cached("coffee_dome", _dome.bind(DOME_AT, Color.WHITE)), base._glass)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts.needle = _part(base, root, "coffee_needle", _needle.bind(Vector3.ZERO), DIAL_AT, false)
	p.parts.lamp = _part(base, root, "coffee_lamp", _lamp, LAMP_AT, false)
	p.parts.lever = _part(base, root, "coffee_lever", _lever.bind(Vector3.ZERO), LEVER_AT)
	var milk := _part(base, root, "coffee_milk", func(k: MeshKit) -> void: k.blob(Vector3.ZERO, Vector3(0.038, 0.004, 0.038), Color("fffaf0"), 4, 16), MILK_AT + Vector3.UP * 0.04, false)
	p.parts.milk = milk
	p.parts.foam = _part(base, root, "coffee_foam", func(k: MeshKit) -> void: k.rod(Vector3.ZERO, Vector3.DOWN, 0.0055, 0.0085, 8, Color("fffaf0")), CUP_AT, false)
	var cup := Node3D.new()
	cup.position = CUP_AT
	root.add_child(cup)
	p.parts.cup = cup
	p.parts.stream = _part(base, root, "coffee_stream", _stream, CUP_AT + Vector3(0, 0.20, 0), false)
	p.parts.puddle = _part(base, root, "coffee_puddle", _puddle, CUP_AT, false)
	p.parts.steam = _steam(base, root, CUP_AT + Vector3(0, 0.10, 0), 0.40, p.id)


static func _furnish_iron(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, _cached("iron_stand", _iron_stand))
	base._block(body, Vector3(0, 0.12, 0), Vector3(0.64, 0.24, 0.36))
	KitchenLooks._pick(base, p, root, "iron", Vector3(0, 0.20, 0.03), Vector3(0.70, 0.42, 0.46))
	var turn := Node3D.new()
	turn.position = IRON_AT
	root.add_child(turn)
	p.parts.turn = turn
	base._mesh(turn, _cached("iron_low", func(k: MeshKit) -> void:
		_half(k, Vector3.ZERO, false)
		_iron_handle(k, Vector3.ZERO)))
	var lid := Node3D.new()
	lid.position = Vector3(0, 0.012, -0.146)
	turn.add_child(lid)
	p.parts.lid = lid
	base._mesh(lid, _cached("iron_top", _half.bind(-lid.position, true)))
	var cake := base._mesh(turn, _cached("iron_waffle", func(k: MeshKit) -> void: ElectricFoodLooks.waffle(k, Vector3(0, -0.018, 0), 0.122, Color("f6dfae"))), mat())
	p.parts.cake = cake
	var tops := Node3D.new()
	tops.position = Vector3(0, 0.014, 0)
	tops.scale = Vector3.ONE * 0.36
	turn.add_child(tops)
	p.parts.tops = tops
	var jug := Node3D.new()
	jug.position = JUG_AT + Vector3.UP * 0.010
	root.add_child(jug)
	base._mesh(jug, _cached("iron_jug", _batter_jug.bind(Vector3.ZERO)))
	p.parts.jug = jug
	p.parts.batter = _part(base, jug, "iron_batter", _batter, Vector3(0, 0.05, 0), false)
	p.parts.flour = _part(base, jug, "iron_flour", _flour_heap, Vector3(0, 0.05, 0), false)
	p.parts.yolk = _part(base, jug, "iron_yolk", _yolk, Vector3(0, 0.05, 0), false)
	p.parts.flow = _part(base, root, "iron_flow", func(k: MeshKit) -> void: k.rod(Vector3.ZERO, Vector3.DOWN, 0.008, 0.014, 8, Color("f8e6b9")), IRON_AT, false)
	p.parts.lamp = _part(base, root, "coffee_lamp", _lamp, Vector3(0.10, 0.048, 0.152), false)
	p.parts.steam = _steam(base, root, IRON_AT + Vector3(0, 0.04, 0), 0.62, p.id)


## The slow parts, when the data changed.
static func dress(base: Base, p: Base.Piece) -> void:
	match p.kind:
		ElectricData.STOVE:
			KitchenLooks._dress_stove(base, p)
			var bake: String = p.data.get("tin", {}).get("bake", "")
			var inside: Node3D = p.parts.inside
			if inside.get_meta("bake", "") != bake:
				inside.set_meta("bake", bake)
				KitchenLooks._clear(inside)
				if not Baking.spec(bake).is_empty():
					base._mesh(inside, BakeLooks.tin_mesh(bake, false)).scale = Vector3.ONE * 0.30
					var body := base._mesh(inside, BakeLooks._cached("rise:" + bake, BakeLooks._body.bind(bake)), BakeLooks.mat())
					body.scale = Vector3.ONE * 0.30
					body.name = "Bake"
					body.set_instance_shader_parameter("bake_batter", Baking.batter(BakeLooks._needs(bake)))
				if Clock.now - float(p.data.get("door_at", -10.0)) < 0.6 and KitchenLooks._near_ear(base, p.pos):
					Sfx.play_at("door", p.pos + ElectricData.DOOR, -14.0, 1.4, 10.0)
		ElectricData.FRYER:
			var ids: Array = Electric.fry(p).food.map(func(row: Dictionary) -> String: return row.id)
			var food: MeshInstance3D = p.parts.food
			if food.get_meta("ids", []) != ids:
				food.set_meta("ids", ids)
				food.mesh = _cached("frying:" + str(ids), _frying.bind(ids)) if not ids.is_empty() else null
		ElectricData.COFFEE:
			var n := int(Electric.coffee(p).get("beans", 0))
			var heap: Node3D = p.parts.beans
			heap.visible = n > 0
			var size := 0.45 + 0.55 * n / ElectricData.HOPPER
			heap.scale = Vector3(lerpf(size, 1.0, 0.6), size * 1.35, lerpf(size, 1.0, 0.6))
		ElectricData.IRON:
			var tops: Array = Electric.iron(p).get("tops", [])
			var root: Node3D = p.parts.tops
			if root.get_meta("tops", []) != tops:
				root.set_meta("tops", tops.duplicate())
				KitchenLooks._clear(root)
				if not tops.is_empty():
					base._mesh(root, ElectricFoodLooks.topping_mesh(tops))


# ------------------------------------------------------------------ every frame

## How warm the plates look: up in a second or two, down slowly.
static func _warmth(p: Base.Piece, delta: float) -> float:
	var lit := KitchenRules.lit(p)
	var warm := move_toward(float(p.parts.get("warm", 1.0 if lit else 0.0)), 1.0 if lit else 0.0, delta * (0.9 if lit else 0.16))
	p.parts.warm = warm
	return warm


static func move(base: Base, p: Base.Piece, delta: float) -> void:
	if p.kind == ElectricData.BAR:
		BarLooks.move(base, p, delta)
		return
	var warm := _warmth(p, delta)
	match p.kind:
		ElectricData.STOVE: _move_stove(base, p, warm)
		ElectricData.FRYER: _move_fryer(p, warm, delta)
		ElectricData.COFFEE: _move_coffee(base, p, warm, delta)
		ElectricData.IRON: _move_iron(p, warm, delta)


static func _move_stove(base: Base, p: Base.Piece, warm: float) -> void:
	var t := Clock.now
	var beat := 0.90 + 0.10 * sin(t * 2.3 + p.id)
	var on: bool = not p.data.get("off", false)
	for i in 2:
		var busy: bool = p.data.has(["pan", "pot"][i])
		var m: MeshInstance3D = p.parts.plates[i]
		var level := move_toward(float(m.get_meta("level", 0.0)), warm if busy else warm * 0.12, 0.02)
		m.set_meta("level", level)
		_heat(m, level * beat)
	for i in 3:
		var busy: bool = p.data.has(["pan", "tin", "pot"][i])
		var m: MeshInstance3D = p.parts.knobs[i]
		_heat(m, (0.10 if on else 0.0) + warm * (1.0 if busy else 0.25) * beat)
		m.rotation.z = lerp_angle(m.rotation.z, -1.9 if busy and on else (-0.35 if on else 0.0), 0.12)
	var bakes: bool = p.data.has("tin")
	_heat(p.parts.coils, warm * beat if bakes else 0.0)
	p.parts.towel.rotation = Vector3(0.05 + 0.035 * sin(t * 1.1 + p.id), 0, 0.03 * sin(t * 0.73))
	for lane: String in KitchenRules.lanes(p.kind):
		if p.data.has(lane):
			KitchenLooks._dress_vessel(base, p, lane)
	if p.parts.inside.has_node("Bake") and bakes:
		var m: MeshInstance3D = p.parts.inside.get_node("Bake")
		m.set_instance_shader_parameter("bake_clock", Vector4(2, t, BakeRules.baked(p), t + 1.0 if KitchenRules.lit(p) else t - 0.6 * (1.0 - warm)))


static func _move_fryer(p: Base.Piece, warm: float, delta: float) -> void:
	var t := Clock.now
	var f := Electric.fry(p)
	var lit := KitchenRules.lit(p)
	var age := Electric.fry_age(p)
	var basket: Node3D = p.parts.basket
	var goal := BASKET_DOWN if f.down else BASKET_UP
	basket.position.y = lerpf(basket.position.y, goal, 1.0 - exp(-9.0 * delta))
	if Clock.now - float(f.get("at", -9.0)) > 4.0 and absf(basket.position.y - goal) > 0.1:
		basket.position.y = goal
	var shake := 1.0 if lit else 0.0
	basket.rotation = Vector3(0.018 * sin(t * 1.3 + p.id) + 0.008 * shake * sin(t * 21.0), 0, 0.022 * sin(t * 0.9) + 0.008 * shake * sin(t * 17.0))
	basket.position.x = 0.003 * shake * sin(t * 23.0)
	_heat(p.parts.food, 0.0, Electric.fry_brown(age), 0.0, float(p.id % 7))
	_heat(p.parts.oil, 0.0, -1.0, 0.25 + 1.5 * warm, float(p.id % 7))
	_heat(p.parts.knob, 0.06 + warm)
	p.parts.knob.rotation.z = lerp_angle(p.parts.knob.rotation.z, -1.9 if f.down else 0.0, 0.12)
	p.parts.bubbles.visible = lit and not f.food.is_empty()
	# Water boils out of the food first. The steam gets thin when it's golden, and dark when it's late.
	var wet := (1.35 - 0.95 * smoothstep(3.0, ElectricData.FRY_GOLD, age) + 0.9 * smoothstep(ElectricData.FRY_DARK, ElectricData.FRY_DARK + 4.0, age)) if lit else 0.0
	p.parts.steam.set_instance_shader_parameter("steam_strength", wet)


static func _move_coffee(base: Base, p: Base.Piece, warm: float, delta: float) -> void:
	var t := Clock.now
	var m := Electric.coffee(p)
	var c := Electric.cup(p)
	var runs := float(c.get("from", 0.0)) > 0.0
	_heat(p.parts.lamp, 0.10 + warm * (0.85 + 0.15 * sin(t * 3.0)))
	p.parts.needle.rotation.z = lerp_angle(p.parts.needle.rotation.z, 0.95 - 1.5 * warm - (0.3 if runs else 0.0) + 0.05 * sin(t * 6.1) * (0.3 + warm), 1.0 - exp(-5.0 * delta))
	p.parts.lever.rotation.x = lerp_angle(p.parts.lever.rotation.x, 0.75 if runs else 0.0, 1.0 - exp(-14.0 * delta))
	p.parts.milk.visible = int(m.get("milk", 0)) > 0
	p.parts.beans.rotation.y = 0.05 * sin(t * 33.0) if BarLooks.grinds(c) else 0.0
	p.parts.beans.position.y = DOME_AT.y + 0.004 + (0.005 * absf(sin(t * 29.0)) if BarLooks.grinds(c) else 0.0)
	# The little jug leans over and pours its foam in.
	var since := t - float(c.get("foam_at", -9.0))
	var lean := smoothstep(0.0, 0.25, since) * (1.0 - smoothstep(1.05, 1.35, since)) if since >= 0.0 else 0.0
	p.parts.jug.position = MILK_AT.lerp(CUP_AT + Vector3(0.105, 0.215, 0.045), lean)
	p.parts.jug.rotation.z = 1.15 * lean
	p.parts.foam.visible = lean > 0.9
	if p.parts.foam.visible:
		p.parts.milk.visible = false
		var drop := p.parts.jug.position + Vector3(-0.056, 0.055, 0.0) as Vector3
		p.parts.foam.position = drop
		p.parts.foam.scale = Vector3(1.0 + 0.12 * sin(t * 27.0), maxf(0.01, drop.y - CUP_AT.y - DrinkLooks.level(0.9) * CUP_SIZE), 1.0)
	p.parts.milk.position.y = MILK_AT.y + 0.020 + 0.007 * int(m.get("milk", 0))
	var root: Node3D = p.parts.cup
	root.visible = not c.is_empty()
	var fill := Electric.fill(c)
	if not c.is_empty():
		DrinkLooks.dress(root, base, c, fill)
		root.position = CUP_AT + Vector3.UP * 0.10 * (1.0 - smoothstep(0.0, 0.25, t - float(c.get("at", -9.0))))
	p.parts.stream.visible = runs
	if runs:
		var from := 0.262 - CUP_AT.y
		var to := DrinkLooks.level(fill) * CUP_SIZE
		p.parts.stream.position = CUP_AT + Vector3(0, from, 0)
		p.parts.stream.scale = Vector3(1.0 + 0.10 * sin(t * 31.0), maxf(0.01, from - to), 1.0)
	p.parts.puddle.visible = c.get("spilt", false) or fill > ElectricData.OVER
	var hot := 0.0 if c.is_empty() or c.kind == "iced" else clampf(fill * 1.6, 0.0, 0.8)
	# With nothing to do a little breath from the spout now and then.
	if c.is_empty() and warm > 0.0:
		hot = 0.4 * warm
	p.parts.steam.set_instance_shader_parameter("steam_strength", hot)


static func _move_iron(p: Base.Piece, warm: float, delta: float) -> void:
	var t := Clock.now
	var w := Electric.iron(p)
	var lit := KitchenRules.lit(p)
	var ease := 1.0 - exp(-8.0 * delta)
	var shut: bool = w.get("shut", false)
	var over := w.has("flip") and shut
	var steams: bool = lit and w.get("food", false) and Electric.side_age(p) < ElectricData.STEAM
	p.parts.turn.rotation.z = lerpf(p.parts.turn.rotation.z, PI if over else 0.0, ease)
	p.parts.lid.rotation.x = lerpf(p.parts.lid.rotation.x, (0.045 + 0.022 * sin(t * 19.0) if steams else 0.02) * -1.0 if shut else LID_OPEN + 0.012 * sin(t * 1.4 + p.id), ease)
	var cake: MeshInstance3D = p.parts.cake
	cake.visible = w.get("food", false)
	if cake.visible:
		var out := smoothstep(0.0, 0.9, t - float(w.get("pour_at", -9.0)))
		var rise := smoothstep(0.0, ElectricData.STEAM, Electric.iron_age(p))
		cake.scale = Vector3(0.25 + 0.75 * out, 0.55 + 0.45 * rise, 0.25 + 0.75 * out)
		_heat(cake, 0.0, Electric.iron_brown(p), 0.0, float(p.id % 5))
	var batter := int(w.get("batter", 0))
	p.parts.batter.visible = batter > 0
	p.parts.batter.position.y = 0.055 + 0.019 * batter
	var wet := 0.060 + 0.019 * batter
	p.parts.flour.visible = w.get("flour", false)
	p.parts.flour.position.y = wet + 0.006
	p.parts.yolk.visible = w.get("egg", false)
	p.parts.yolk.position.y = wet + 0.006
	# The jug leans over and pours by itself.
	var gone := t - float(w.get("pour_at", -9.0))
	var lean := smoothstep(0.0, 0.25, gone) * (1.0 - smoothstep(0.9, 1.25, gone)) if gone >= 0.0 else 0.0
	var stir := t - float(w.get("mix_at", -9.0))
	p.parts.jug.position = (JUG_AT + Vector3.UP * 0.010).lerp(Vector3(0.045, 0.315, 0.0), lean) + Vector3(0.010 * sin(stir * 26.0) * float(stir >= 0.0 and stir < 0.6), 0, 0)
	p.parts.jug.rotation.z = 1.25 * lean + 0.012 * sin(t * 1.7) * float(batter > 0)
	p.parts.flow.visible = lean > 0.85
	if p.parts.flow.visible:
		p.parts.flow.position = Vector3(-0.085, 0.355, 0.0)
		p.parts.flow.scale = Vector3(1, 0.355 - IRON_AT.y + 0.01, 1)
	_heat(p.parts.lamp, 0.10 + warm * (0.8 + 0.2 * sin(t * 2.6)))
	var strength := 0.0
	if lit and w.get("food", false):
		var side := Electric.side_age(p)
		strength = 1.35 * (1.0 - smoothstep(ElectricData.STEAM - 0.9, ElectricData.STEAM, side)) + 1.0 * smoothstep(ElectricData.SIDE_DARK, ElectricData.SIDE_DARK + 3.0, side)
	p.parts.steam.set_instance_shader_parameter("steam_strength", strength)
