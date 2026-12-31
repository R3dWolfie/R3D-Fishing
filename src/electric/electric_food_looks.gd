class_name ElectricFoodLooks
extends RefCounted
## Fried things and waffles: in the basket, in the iron, on a plate and in the paws. Plates are
## about one unit across, like every other dish.

const GOLD := Color("eeb044")
const CRUST := Color("d98a35")
const CREAM := Color("fff6e4")


static func serve(k: MeshKit, shape: String, main: Color, trim: Color, y: float) -> bool:
	var at := Vector3.UP * y
	match shape:
		"fries":
			_cone_of_fries(k, at, main, trim)
		"fishchips":
			for i in 13:
				var a := i * 2.399
				stick(k, at + Vector3(-0.13 + cos(a) * 0.045 * sqrt(i), 0.03 + 0.016 * (i % 5), sin(a) * 0.062 * sqrt(i)), a * 1.7, 0.125, trim.lightened(0.04 * (i % 3)))
			fillet(k, at + Vector3(0.14, 0.050, -0.06), 1.35, 1.0, main)
			fillet(k, at + Vector3(0.12, 0.105, 0.07), 1.75, 0.92, main.lightened(0.07))
			CafeDishes._lemon(k, at + Vector3(-0.04, 0.02, 0.29), 0.3, Color("f6d34a"))
			_dip(k, at + Vector3(0.02, 0.0, -0.29), Color("93bd62"))
		"crisps":
			for i in 7:
				var a := i * TAU / 6.0
				var r := 0.21 if i < 6 else 0.02
				curl(k, at + Vector3(cos(a) * r, 0.038 if i < 6 else 0.075, sin(a) * r), a + 0.6, 1.28, main.lightened(0.05 * (i % 3)))
			_dip(k, at + Vector3(0.0, 0.02, 0.0), Color("ef7d5c"))
		"bites":
			for i in 8:
				var a := i * TAU / 5.0 if i < 5 else 0.6 + i * TAU / 3.0
				var r := 0.20 if i < 5 else 0.085
				lump(k, at + Vector3(cos(a) * r, 0.055 if i < 5 else 0.135, sin(a) * r), a, 0.082, main.lightened(0.05 * (i % 3)), i)
				if i < 5:
					k.blob(at + Vector3(cos(a + 0.3) * (r + 0.07), 0.055, sin(a + 0.3) * (r + 0.07)), Vector3(0.026, 0.020, 0.026), trim, 5, 9)
			_dip(k, at + Vector3(0.0, 0.0, 0.32), Color("e8923c"))
		"tempura":
			_tempura(k, at, main, trim)
		"waffle":
			waffle(k, at + Vector3.UP * 0.012, 0.33, GOLD)
			Homely._soft(k, at + Vector3(0.02, 0.098, -0.01), Vector3(0.10, 0.042, 0.085), 0.016, Color("fdeaa2"), Basis(Vector3.UP, 0.5))
		_:
			return false
	return true


## A potato stick with square ends that aren't sharp.
static func stick(k: MeshKit, at: Vector3, turn: float, long: float, col: Color, up := 0.10) -> void:
	Homely._soft(k, at, Vector3(long * 1.75, 0.022 * long / 0.078, 0.022 * long / 0.078), 0.006, col, Basis(Vector3.UP, turn) * Basis(Vector3.BACK, up * sin(turn * 3.0)))


static func fillet(k: MeshKit, at: Vector3, turn: float, size: float, col: Color) -> void:
	var b := Basis(Vector3.UP, turn)
	for i in 5:
		var t := i / 4.0
		var fat := [0.055, 0.078, 0.080, 0.066, 0.045][i] * size as float
		k.blob(at + b * Vector3(lerpf(-0.135, 0.15, t) * size, 0.004 * sin(i * 2.1), 0.010 * sin(i * 1.7) * size), Vector3(0.062 * size, fat * 0.52, fat), col.lightened(0.05 * (i % 2)), 6, 11)
	for i in 6:
		var a := i * 2.4
		k.blob(at + b * Vector3((-0.12 + 0.05 * i) * size, 0.036 * size, 0.035 * cos(a) * size), Vector3(0.016, 0.009, 0.013) * size, col.lightened(0.18), 4, 7)
	# A bit of tail looks out, so it's a fish.
	for s: float in [-1.0, 1.0]:
		k.blob(at + b * Vector3(0.215 * size, 0.004, s * 0.030 * size), Vector3(0.040, 0.011, 0.024) * size, col.darkened(0.14), 5, 9)


## A shrimp curled up, with its tail.
static func curl(k: MeshKit, at: Vector3, turn: float, size: float, col: Color) -> void:
	for i in 6:
		var a := turn + i * 0.62
		var fat := (0.034 - 0.0032 * i) * size
		k.blob(at + Vector3(cos(a) * 0.042, 0.004 * (i % 2), sin(a) * 0.042) * size, Vector3(fat, fat * 0.86, fat), col.lightened(0.09 * (i % 2)), 5, 9)
	var end := turn + 6 * 0.62
	for s: float in [-0.35, 0.35]:
		var a := end + s
		k.blob(at + Vector3(cos(end) * 0.042 + cos(a + 1.3) * 0.020, 0.0, sin(end) * 0.042 + sin(a + 1.3) * 0.020) * size, Vector3(0.018, 0.008, 0.012) * size, Color("ef6f51"), 4, 8)


static func lump(k: MeshKit, at: Vector3, turn: float, r: float, col: Color, n := 0) -> void:
	k.blob(at, Vector3(r, r * 0.80, r * 0.92), col, 6, 11)
	for i in 5:
		var a := turn + i * 1.9 + n
		k.blob(at + Vector3(cos(a) * r * 0.66, r * (0.42 - 0.2 * (i % 3)), sin(a) * r * 0.62), Vector3.ONE * r * 0.36, col.lightened(0.10 * (i % 3)), 4, 7)


## Fries in a paper cone lie better on a plate in a heap, some stand up.
static func _cone_of_fries(k: MeshKit, at: Vector3, main: Color, trim: Color) -> void:
	for i in 26:
		var a := i * 2.399
		var r := 0.046 * sqrt(i)
		stick(k, at + Vector3(cos(a) * r, 0.028 + 0.115 * (1.0 - r / 0.24) + 0.012 * (i % 3), sin(a) * r), a * 1.9 + i, 0.135, main.lightened(0.05 * (i % 4)).lerp(CRUST, 0.10 * (i % 3)), 0.35)
	_dip(k, at + Vector3(0.27, 0.0, 0.13), Color("d8452f"))
	for i in 9:
		var a := i * 2.1
		k.blob(at + Vector3(cos(a) * 0.05 * sqrt(i), 0.172 - 0.012 * i, sin(a) * 0.05 * sqrt(i)), Vector3(0.007, 0.005, 0.007), trim.lightened(0.3), 3, 5)


static func _dip(k: MeshKit, at: Vector3, col: Color) -> void:
	KitchenLooks.profile(k, at, [Vector2(0.040, 0.0), Vector2(0.062, 0.018), Vector2(0.076, 0.052), Vector2(0.071, 0.060), Vector2(0.062, 0.050), Vector2(0.0, 0.045)], DishLooks.RIM, 1.0, 18)
	k.blob(at + Vector3.UP * 0.046, Vector3(0.061, 0.012, 0.061), col, 5, 16)


## Each vegetable in a thin lacy coat, its own colour showing at one end.
static func _tempura(k: MeshKit, at: Vector3, coat: Color, trim: Color) -> void:
	# Two carrot sticks, two slices of pumpkin and a leaf of green.
	for i in 3:
		var from := at + Vector3(-0.24, 0.045 + 0.02 * i, -0.15 + 0.10 * i)
		var to := from + Vector3(0.27, 0.035, -0.02)
		k.rod(from, to, 0.040, 0.034, 10, coat.lightened(0.06 * i))
		k.blob(from, Vector3.ONE * 0.040, coat.lightened(0.06 * i), 5, 9)
		k.rod(to, to + Vector3(0.055, 0.006, -0.004), 0.027, 0.013, 9, trim)
		for j in 5:
			k.blob(from.lerp(to, j / 4.0) + Vector3(0, 0.028 - 0.02 * (j % 2), 0.028 * (1 if j % 2 else -1)), Vector3(0.022, 0.017, 0.022), coat.lightened(0.16), 4, 7)
	for i in 2:
		var mid := at + Vector3(0.17, 0.055 + 0.045 * i, 0.05 + 0.10 * i)
		for j in 7:
			var a := -1.3 + j * 0.43
			var spot := mid + Vector3(cos(a) * 0.105, 0, sin(a) * 0.105)
			k.blob(spot, Vector3(0.046, 0.034, 0.046), coat.lightened(0.05 * (j % 3)), 5, 9)
			if j % 2 == 0:
				k.blob(spot + Vector3(cos(a) * 0.040, 0.004, sin(a) * 0.040), Vector3(0.020, 0.020, 0.020), Color("ff9c44"), 5, 8)
	for i in 3:
		k.blob(at + Vector3(-0.02 + 0.075 * i, 0.05, 0.27 - 0.02 * i), Vector3(0.070, 0.016, 0.052), Color("6f9f5a").lerp(coat, 0.35), 5, 9)
		k.blob(at + Vector3(-0.03 + 0.075 * i, 0.064, 0.27 - 0.02 * i), Vector3(0.040, 0.014, 0.030), coat.lightened(0.12), 4, 8)
	_dip(k, at + Vector3(-0.03, 0.0, -0.29), Color("8a4f2c"))


# ------------------------------------------------------------------ waffles

## Round, with a fat rim and little squares pressed into it.
static func waffle(k: MeshKit, at: Vector3, r: float, col: Color) -> void:
	var s := r / 0.33
	KitchenLooks.profile(k, at, [Vector2(0.0, 0.0), Vector2(0.285, 0.0), Vector2(0.325, 0.018), Vector2(0.330, 0.040), Vector2(0.310, 0.060), Vector2(0.285, 0.052), Vector2(0.0, 0.050)].map(func(v: Vector2) -> Vector2: return v * s), col.darkened(0.10), 1.0, 30)
	for i in 6:
		var x := (-0.25 + i * 0.10) * s
		var z := sqrt(maxf(0.0, 0.300 * 0.300 * s * s - x * x))
		Homely._soft(k, at + Vector3(x, 0.054 * s, 0), Vector3(0.036 * s, 0.040 * s, z * 2.0), 0.011 * s, col)
		Homely._soft(k, at + Vector3(0, 0.0525 * s, x), Vector3(z * 2.0, 0.040 * s, 0.036 * s), 0.011 * s, col.lightened(0.03))


static func topped(id: String) -> ArrayMesh:
	return ElectricLooks._cached("dish:" + id, func(k: MeshKit) -> void:
		DishLooks._plate(k, false, DishLooks.RIM.lerp(Color("f4c777"), 0.5))
		food_of(k, id, 0.077))


static func food(id: String) -> ArrayMesh:
	return ElectricLooks._cached("only:" + id, food_of.bind(id, 0.077))


static func food_of(k: MeshKit, id: String, y: float) -> void:
	waffle(k, Vector3.UP * (y + 0.012), 0.33, GOLD)
	toppings(k, Vector3.UP * (y + 0.085), Array(id.get_slice(":", 1).split(".", false)))


## On the waffle in the iron, the same as later on the plate.
static func topping_mesh(tops: Array) -> ArrayMesh:
	return ElectricLooks._cached("tops:" + ".".join(PackedStringArray(tops)), toppings.bind(Vector3.UP * 0.02, tops))


static func toppings(k: MeshKit, at: Vector3, tops: Array) -> void:
	for i in tops.size():
		var side := Vector3.ZERO if tops.size() == 1 else Vector3(-0.12 if i == 0 else 0.12, 0.0, 0.03 if i == 0 else -0.03)
		_top(k, at + side, tops[i], i)


static func _top(k: MeshKit, at: Vector3, top: String, n: int) -> void:
	if top.begins_with(ElectricFood.ICE):
		var id := top.trim_prefix(ElectricFood.ICE)
		var col := ScoopData.ice_color(id)
		k.blob(at + Vector3.UP * 0.075, Vector3(0.118, 0.108, 0.118), col, 8, 16)
		for i in 9:
			var a := TAU * i / 9.0
			k.blob(at + Vector3(cos(a) * 0.098, 0.016, sin(a) * 0.098), Vector3(0.038, 0.022, 0.038), col.darkened(0.04), 5, 9)
		for i in 6:
			var a := i * 2.4
			k.blob(at + Vector3(cos(a) * 0.078, 0.110 + 0.02 * (i % 3), sin(a) * 0.078), Vector3(0.013, 0.013, 0.013), ScoopData.bits_color(id), 4, 6)
		return
	match top:
		"cherry":
			for i in 4:
				var a := i * TAU / 4.0 + n
				var p := at + Vector3(cos(a) * 0.066, 0.036, sin(a) * 0.066) * (1.0 if i else 0.4)
				k.blob(p, Vector3.ONE * 0.046, Color("c2263f"), 7, 12)
				k.blob(p + Vector3(-0.014, 0.028, 0.012), Vector3(0.011, 0.008, 0.011), Color("f7a3a8"), 4, 7)
				k.rod(p + Vector3.UP * 0.040, p + Vector3(0.022, 0.100, 0.012), 0.005, 0.004, 5, Color("6f8a3e"))
		"apple":
			for i in 5:
				var turn := Basis(Vector3.UP, i * 0.50 - 1.0 + n) * Basis(Vector3.RIGHT, 0.25)
				var p := at + Vector3(-0.09 + i * 0.045, 0.024 + 0.010 * i, 0.03 * sin(i * 1.4))
				Homely._soft(k, p, Vector3(0.024, 0.056, 0.135), 0.011, Color("fbeec2"), turn)
				k.blob(p + turn * Vector3(0, 0.030, 0), Vector3(0.0135, 0.010, 0.064), Color("d8483c"), 4, 8)
		"lemon":
			for i in 2:
				CafeDishes._lemon(k, at + Vector3(-0.045 + 0.09 * i, 0.012 + 0.018 * i, 0.03 - 0.06 * i), i * 0.7, Color("f6d34a"))
		"honey":
			var gold := Color("f0a01f")
			k.blob(at + Vector3.UP * 0.008, Vector3(0.115, 0.017, 0.098), gold, 5, 16)
			for i in 6:
				var a := i * TAU / 6.0 + 0.4
				k.blob(at + Vector3(cos(a) * 0.112, 0.004, sin(a) * 0.10), Vector3(0.044, 0.013, 0.036), gold.lightened(0.05 * (i % 2)), 4, 9)
			k.blob(at + Vector3(-0.03, 0.022, 0.02), Vector3(0.034, 0.006, 0.020), Color("ffe08c"), 4, 8)
		"coconut":
			for i in 4:
				k.blob(at + Vector3(0.008 * sin(i * 2.0), 0.022 + 0.036 * i, 0.008 * cos(i * 2.0)), Vector3(0.105 - 0.026 * i, 0.034, 0.105 - 0.026 * i), CREAM, 6, 14)
			for i in 9:
				var a := i * 2.4
				Homely._soft(k, at + Vector3(cos(a) * (0.03 + 0.007 * i), 0.128 - 0.010 * i, sin(a) * (0.03 + 0.007 * i)), Vector3(0.034, 0.007, 0.011), 0.003, Color("e8cfa0"), Basis(Vector3.UP, a * 1.7))
		"chocolate":
			var brown := Color("5c3423")
			for i in 5:
				var x := -0.10 + i * 0.05
				var z := 0.095 if i % 2 else -0.095
				k.rod(at + Vector3(x, 0.012, z), at + Vector3(x + 0.05, 0.012, -z), 0.014, 0.014, 8, brown)
				k.blob(at + Vector3(x + 0.05, 0.012, -z), Vector3.ONE * 0.0145, brown, 5, 8)
			for i in 3:
				Homely._soft(k, at + Vector3(-0.05 + 0.05 * i, 0.040, 0.02 * (i - 1)), Vector3(0.050, 0.030, 0.050), 0.009, brown.lightened(0.10), Basis(Vector3.UP, i * 0.9))
