class_name CafeDishes
## The plates a restaurant is proud of: a platter to share, chowder in a loaf, skewers from the
## deep water, a fish on ice and a berry shell. Their rows are in Cookbook.DISHES like any other.

const SHELL := Color("f6b7a4")
const CREAM := Color("fff0d2")


static func serve(k: MeshKit, shape: String, main: Color, trim: Color, y: float) -> bool:
	var at := Vector3.UP * y
	match shape:
		"platter":
			_platter(k, at, main, trim)
		"loaf":
			_loaf_bowl(k, at, main, trim)
		"ice":
			_on_ice(k, at, main, trim)
		"berries":
			_berry_shell(k, at, main, trim)
		"bigskewers":
			_skewers(k, at, main, trim)
		_:
			return false
	return true


## A crab in the middle, prawns and open mussels all round, lemon in between.
static func _platter(k: MeshKit, at: Vector3, main: Color, trim: Color) -> void:
	for i in 9:
		var a := i * TAU / 9.0
		var leaf := at + Vector3(cos(a) * 0.36, 0.012, sin(a) * 0.36)
		k.blob(leaf, Vector3(0.095, 0.02, 0.06), DishLooks.LEAF.lightened(0.07 * (i % 3)), 4, 9)
	k.blob(at + Vector3(0, 0.075, 0), Vector3(0.155, 0.085, 0.125), main, 7, 15, 0.0, null, CREAM)
	for s: float in [-1.0, 1.0]:
		k.blob(at + Vector3(s * 0.19, 0.085, -0.10), Vector3(0.068, 0.056, 0.05), main.lightened(0.08), 6, 11)
		k.blob(at + Vector3(s * 0.215, 0.10, -0.155), Vector3(0.036, 0.03, 0.048), main.lightened(0.08), 5, 9)
		k.rod(at + Vector3(s * 0.05, 0.14, -0.09), at + Vector3(s * 0.055, 0.19, -0.11), 0.012, 0.012, 6, main)
		k.blob(at + Vector3(s * 0.055, 0.20, -0.115), Vector3.ONE * 0.026, Color("3a2f3a"), 5, 9)
		for i in 3:
			k.rod(at + Vector3(s * 0.12, 0.06, -0.03 + i * 0.06), at + Vector3(s * 0.25, 0.02, -0.02 + i * 0.085), 0.018, 0.011, 6, main.darkened(0.06))
	for i in 5:
		var a := 0.7 + i * TAU / 5.0
		DishLooks._prawn(k, at + Vector3(cos(a) * 0.28, 0.04, sin(a) * 0.28), Color("ffa287"), a, 0.86)
	for i in 5:
		var a := 1.33 + i * TAU / 5.0
		var p := at + Vector3(cos(a) * 0.30, 0.035, sin(a) * 0.30)
		if i % 2 == 0:
			k.blob(p, Vector3(0.075, 0.034, 0.05), Color("4d4a72"), 6, 11)
			k.blob(p + Vector3.UP * 0.022, Vector3(0.052, 0.022, 0.034), Color("f3b06a"), 5, 9)
		else:
			_lemon(k, p + Vector3.UP * 0.012, a, trim)


static func _lemon(k: MeshKit, at: Vector3, turn: float, col: Color) -> void:
	k.blob(at, Vector3(0.062, 0.020, 0.062), col, 5, 14)
	k.blob(at + Vector3.UP * 0.012, Vector3(0.050, 0.013, 0.050), CREAM, 4, 14)
	for i in 6:
		var a := turn + i * TAU / 6.0
		k.blob(at + Vector3(cos(a) * 0.027, 0.020, sin(a) * 0.027), Vector3(0.017, 0.006, 0.012), col.lightened(0.18), 4, 7)


## A round loaf with its lid leaning on it, full to the brim.
static func _loaf_bowl(k: MeshKit, at: Vector3, main: Color, trim: Color) -> void:
	var crust := Color("c98343")
	KitchenLooks.profile(k, at, [Vector2(0.001, 0.0), Vector2(0.20, 0.0), Vector2(0.285, 0.055), Vector2(0.305, 0.13), Vector2(0.275, 0.205), Vector2(0.245, 0.225), Vector2(0.215, 0.20)], crust, 1.0, 24)
	Homely._hoop(k, at + Vector3.UP * 0.213, 0.245, 0.022, Color("f4dcae"), Basis.IDENTITY, 24)
	k.blob(at + Vector3.UP * 0.19, Vector3(0.225, 0.028, 0.225), main, 5, 22)
	for i in 7:
		var a := i * 2.4
		var p := at + Vector3(cos(a), 0, sin(a)) * (0.045 + 0.022 * i) + Vector3.UP * 0.212
		if i % 3 == 0:
			DishLooks._fillets(k, p, CREAM, trim, 0.26)
		else:
			Homely._soft(k, p, Vector3(0.055, 0.036, 0.05), 0.014, trim if i % 2 else Color("f08c4a"), Basis(Vector3.UP, a))
	k.blob(at + Vector3(0.02, 0.222, 0.01), Vector3(0.024, 0.008, 0.032), DishLooks.LEAF, 4, 8)
	var lid := at + Vector3(0.30, 0.10, 0.10)
	k.blob(lid, Vector3(0.15, 0.072, 0.15), crust.lightened(0.06), 6, 16)
	for i in 3:
		k.rod(lid + Vector3(-0.07 + i * 0.07, 0.062, -0.05), lid + Vector3(-0.06 + i * 0.07, 0.062, 0.05), 0.010, 0.010, 5, Color("f7e3b8"))


## A whole little fish asleep on crushed ice.
static func _on_ice(k: MeshKit, at: Vector3, main: Color, trim: Color) -> void:
	for i in 26:
		var a := i * 2.399
		var r := 0.066 * sqrt(i)
		Homely._soft(k, at + Vector3(cos(a) * r, 0.022 + 0.010 * (i % 3), sin(a) * r), Vector3(0.082, 0.06, 0.074), 0.02, Color("d6f0f6").lightened(0.06 * (i % 3)), Basis(Vector3(0.4, 1, 0.1).normalized(), a))
	# A round head, thin slices for a body and a tail, so you can see who it was.
	k.blob(at + Vector3(-0.245, 0.088, 0.0), Vector3(0.092, 0.05, 0.095), main, 7, 13, 0.0, null, CREAM)
	k.blob(at + Vector3(-0.27, 0.126, 0.035), Vector3(0.017, 0.010, 0.017), Color("fffaf0"), 5, 9)
	k.blob(at + Vector3(-0.272, 0.134, 0.035), Vector3(0.010, 0.006, 0.010), Color("3a2f3a"), 5, 8)
	k.blob(at + Vector3(-0.21, 0.10, 0.09), Vector3(0.04, 0.012, 0.03), Color("ef7f32"), 4, 9)
	for i in 5:
		var x := -0.135 + i * 0.074
		k.blob(at + Vector3(x, 0.082, 0.012 * sin(i * 1.3)), Vector3(0.050, 0.024, 0.088 - 0.011 * i), main.lightened(0.06 * (i % 2)), 5, 12, 0.0, null, CREAM)
	for s: float in [-1.0, 1.0]:
		k.blob(at + Vector3(0.265, 0.082, 0.045 * s), Vector3(0.062, 0.014, 0.036), Color("ef7f32"), 4, 9)
	for i in 3:
		_lemon(k, at + Vector3(-0.16 + i * 0.12, 0.075, 0.20 - 0.02 * i), i, trim)
	DishLooks._greens(k, at + Vector3(0.10, 0.085, -0.18))


## Red berries and cream in half a scallop.
static func _berry_shell(k: MeshKit, at: Vector3, main: Color, trim: Color) -> void:
	CafeLooks.scallop(k, at + Vector3(0, 0.014, 0.24), 0.40, 0.034, SHELL, Basis(Vector3.RIGHT, -PI * 0.5 + 0.10))
	for i in 4:
		var a := i * 1.7
		k.blob(at + Vector3(cos(a) * 0.06, 0.085 + 0.030 * i, 0.03 + sin(a) * 0.05), Vector3(0.155 - i * 0.03, 0.055, 0.135 - i * 0.026), CREAM.lightened(0.04), 6, 14)
	for i in 9:
		var a := i * 2.399
		var r := 0.05 + 0.035 * sqrt(i)
		var p := at + Vector3(cos(a) * r, 0.17 - 0.012 * i, 0.03 + sin(a) * r)
		k.blob(p, Vector3.ONE * 0.034, main.lightened(0.06 * (i % 3)), 6, 10)
		k.blob(p + Vector3(-0.010, 0.022, -0.008), Vector3.ONE * 0.007, Color("fff4ea"), 4, 6)
	Homely._path(k, [at + Vector3(-0.16, 0.12, 0.10), at + Vector3(-0.05, 0.19, 0.02), at + Vector3(0.06, 0.18, 0.06), at + Vector3(0.15, 0.10, 0.00)], 0.010, trim)
	k.blob(at + Vector3(0.03, 0.215, 0.02), Vector3(0.012, 0.03, 0.022), DishLooks.LEAF, 4, 8)


## Three long skewers over a bed of corn, with edges from the fire.
static func _skewers(k: MeshKit, at: Vector3, main: Color, trim: Color) -> void:
	for i in 20:
		var a := i * 2.399
		k.blob(at + Vector3(cos(a), 0, sin(a) * 0.72) * (0.055 * sqrt(i)) + Vector3.UP * 0.014, Vector3(0.030, 0.020, 0.026), trim.lightened(0.07 * (i % 2)), 4, 7)
	for j in 3:
		var z := -0.13 + j * 0.13
		var tilt := 0.06 * (j - 1)
		k.rod(at + Vector3(-0.38, 0.055 + 0.01 * j, z - tilt), at + Vector3(0.38, 0.07 + 0.01 * j, z + tilt), 0.012, 0.006, 6, Color("a36243"))
		for i in 5:
			var t := -0.22 + i * 0.11
			var p := at + Vector3(t, 0.075 + 0.01 * j, z + tilt * t / 0.38)
			if i % 2 == 0:
				Homely._soft(k, p, Vector3(0.095, 0.075, 0.085), 0.024, main.lightened(0.05 * (i % 3)))
				k.rod(p + Vector3(-0.028, 0.038, -0.034), p + Vector3(0.012, 0.038, 0.034), 0.007, 0.007, 5, main.darkened(0.45))
				k.rod(p + Vector3(0.008, 0.038, -0.034), p + Vector3(0.042, 0.038, 0.028), 0.007, 0.007, 5, main.darkened(0.45))
			else:
				k.blob(p, Vector3(0.034, 0.042, 0.046), Color("e65b49") if j % 2 else DishLooks.LEAF.lightened(0.1), 6, 10)
	DishLooks._greens(k, at + Vector3(0.0, 0.03, 0.24))
