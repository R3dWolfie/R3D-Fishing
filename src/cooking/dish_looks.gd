class_name DishLooks
## Rounded stoneware and little portions you can tell apart from across the table.

const CREAM := Color("fff0d2")
const RIM := Color("76aca0")
const LEAF := Color("6f9557")
static var _dishes := {}


static func mesh(id: String) -> ArrayMesh:
	if id.begins_with(OwnDish.MARK):
		return OwnDishLooks.mesh(id)
	if id.begins_with(ElectricFood.WAFFLE + ":"):
		return ElectricFoodLooks.topped(id)
	if id.begins_with("cup:"):
		return DrinkLooks.mesh(id)
	if id.contains(":"):
		return BakeLooks.dish(id)
	if not _dishes.has(id):
		var k := MeshKit.new()
		var row: Array = Cookbook.DISHES[id]
		var main := Color(row[5])
		var trim := Color(row[6])
		var soup: bool = row[1] == "pot"
		_plate(k, soup, RIM.lerp(trim, 0.55))
		if soup:
			k.blob(Vector3(0, 0.123, 0), Vector3(0.36, 0.038, 0.36), main, 6, 24)
		if id == "grape_prawns":
			SeaFarmLooks.grape_bed(k)
		_serve(k, row[4], main, trim, 0.151 if soup else 0.077)
		_dishes[id] = k.commit()
	return _dishes[id]


static func _plate(k: MeshKit, soup: bool, edge: Color) -> void:
	var y := 0.147 if soup else 0.084
	KitchenLooks.profile(k, Vector3.ZERO, [
		Vector2(0.21, -0.012), Vector2(0.31, 0.001), Vector2(0.41, y * 0.65),
		Vector2(0.463, y * 0.92), Vector2(0.47, y),
	], CREAM, 1.0, 28)
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.47, y), Vector2(0.461, y + 0.014),
		Vector2(0.441, y + 0.017), Vector2(0.421, y + 0.008)], edge, 1.0, 28)
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.421, y + 0.008), Vector2(0.395, y - 0.013),
		Vector2(0.31, 0.052), Vector2(0.001, 0.047)], CREAM, 1.0, 28)
	for i in 10:
		var a := i * TAU / 10.0
		var at := Vector3(cos(a) * 0.416, y + 0.010, sin(a) * 0.416)
		k.blob(at, Vector3(0.020, 0.012, 0.020), edge, 3, 6)


static func _serve(k: MeshKit, shape: String, main: Color, trim: Color, y: float) -> void:
	var center := Vector3.UP * y
	if CafeDishes.serve(k, shape, main, trim, y) or ElectricFoodLooks.serve(k, shape, main, trim, y):
		return
	match shape:
		"fillet":
			for i in 2:
				var at := center + Vector3(-0.08 + i * 0.16, 0.04 + 0.014 * i, -0.115 + i * 0.2)
				_fillets(k, at, main.lightened(0.075 * i), trim)
			_greens(k, center + Vector3(0.24, 0.026, 0.09))
		"fold":
			var at := center + Vector3(-0.025, 0.042, 0)
			k.blob(at, Vector3(0.28, 0.089, 0.19), main, 8, 16)
			Homely._path(k, [at + Vector3(-0.23, 0.023, 0.086), at + Vector3(-0.12, 0.043, 0.149), at + Vector3(0.06, 0.033, 0.169), at + Vector3(0.23, 0.02, 0.095)], 0.028, main.darkened(0.19))
			for i in 5:
				_cap(k, at + Vector3(-0.16 + i * 0.077, 0.051, 0.109 + 0.04 * sin(i * 1.1)), trim, 0.046)
		"cakes":
			for i in 3:
				var a := i * TAU / 3.0
				var at := center + Vector3(cos(a) * 0.17, 0.041, sin(a) * 0.16)
				k.blob(at, Vector3(0.138, 0.064, 0.116), main.darkened(0.13), 6, 12)
				k.blob(at + Vector3.UP * 0.034, Vector3(0.11, 0.037, 0.095), main, 5, 12)
				for j in 4:
					var turn := j * 2.4
					k.blob(at + Vector3(cos(turn) * 0.063, 0.062, sin(turn) * 0.061), Vector3(0.023, 0.013, 0.014), trim, 4, 7)
			_greens(k, center + Vector3(0.015, 0.045, 0.005))
		"tiles", "batons":
			for i in 6:
				var at := center + Vector3(-0.20 + i % 3 * 0.18, 0.04 + i % 2 * 0.04, -0.12 + i / 3 * 0.19)
				if shape == "tiles":
					Homely._soft(k, at, Vector3(0.21, 0.055, 0.12), 0.025, main.lightened(i * 0.036), Basis(Vector3.UP, 0.6 + 0.36 * i))
				else:
					var tip := at + Vector3(0.09 * cos(i), 0.024, 0.1)
					k.rod(at, tip, 0.05, 0.028, 8, main.lightened(i * 0.025))
					k.blob(tip, Vector3.ONE * 0.027, main, 4, 8)
				k.blob(at + Vector3(0.031, 0.047, 0), Vector3(0.037, 0.014, 0.026), trim, 4, 7)
			_greens(k, center + Vector3(0.0, 0.033, -0.22))
		"skewers":
			for j in 2:
				var z := -0.1 + j * 0.16
				k.rod(center + Vector3(-0.32, 0.031, z), center + Vector3(0.32, 0.054, z + 0.022), 0.012, 0.004, 6, Color("a36243"))
				for i in 4:
					var at := center + Vector3(-0.19 + i * 0.123, 0.053, z)
					if i % 2:
						_prawn(k, at, main, i * 0.65, 0.64)
					else:
						k.blob(at, Vector3(0.058, 0.052, 0.067), trim, 6, 10)
		"noodles", "swirl":
			for j in (4 if shape == "noodles" else 2):
				var strand: Array[Vector3] = []
				for i in 21:
					var a := i * 0.29 + j * 1.6
					var r := 0.055 + i * 0.009 + j * 0.006
					strand.append(center + Vector3(cos(a) * r, 0.012 + sin(a * 3.0) * 0.009, sin(a) * r))
				Homely._path(k, strand, 0.015 if shape == "noodles" else 0.021, trim.lightened(j * 0.08))
			k.blob(center + Vector3.UP * 0.023, Vector3(0.066, 0.022, 0.052), CREAM, 6, 9)
		"stars":
			for i in 5:
				var a := i * TAU / 5.0
				var at := center + Vector3(cos(a) * 0.20, 0.025, sin(a) * 0.20)
				_cap(k, at, trim, 0.063)
				k.blob(at + Vector3.UP * 0.033, Vector3(0.018, 0.015, 0.018), MeshKit.glow(CREAM, 0.18), 5, 8)
			_greens(k, center + Vector3.UP * 0.032)
		"shells", "claws", "prawns":
			for i in 4:
				var a := i * TAU / 4.0 + 0.34
				var at := center + Vector3(cos(a) * 0.19, 0.024, sin(a) * 0.18)
				if shape == "prawns":
					_prawn(k, at, trim, a, 0.82)
				elif shape == "shells":
					k.blob(at, Vector3(0.092, 0.052, 0.069), trim, 6, 10)
					k.blob(at + Vector3(0.015, 0.03, 0.012), Vector3(0.062, 0.025, 0.049), CREAM, 5, 9)
					k.blob(at + Vector3(0.021, 0.047, 0.004), Vector3(0.044, 0.021, 0.031), Color("e7a477"), 5, 8)
				else:
					k.blob(at, Vector3(0.077, 0.043, 0.063), trim, 5, 10)
					for z: float in [-0.034, 0.035]:
						k.blob(at + Vector3(0.069, 0.022, z), Vector3(0.064, 0.035, 0.027), trim.lightened(0.17), 5, 9)
			_greens(k, center + Vector3.UP * 0.023)
		_:
			for i in (15 if shape == "peas" else 10):
				var a := i * 2.399
				var r := 0.067 + 0.055 * sqrt(i)
				var at := center + Vector3(cos(a) * r, 0.028 + 0.018 * sin(i), sin(a) * r)
				var tint := trim if i % 3 else main.lightened(0.20)
				if shape == "peas":
					k.blob(at, Vector3.ONE * (0.032 + 0.008 * (i % 3)), tint, 5, 9)
				elif shape == "broth" and i % 2 == 0:
					_fillets(k, at, tint, CREAM, 0.45)
				else:
					Homely._soft(k, at, Vector3(0.092, 0.066, 0.082), 0.025, tint, Basis(Vector3.UP, a))
			_greens(k, center + Vector3(0.19, 0.025, 0.10))


static func _fillets(k: MeshKit, at: Vector3, main: Color, trim: Color, size := 1.0) -> void:
	k.blob(at, Vector3(0.21, 0.056, 0.096) * size, main, 6, 14, 0.0, null, main.darkened(0.30))
	for i in 4:
		var x := (-0.105 + i * 0.067) * size
		k.rod(at + Vector3(x, 0.048 * size, -0.036 * size), at + Vector3(x + 0.031 * size, 0.046 * size, 0.047 * size), 0.011 * size, 0.01 * size, 6, trim)


static func _cap(k: MeshKit, at: Vector3, col: Color, r: float) -> void:
	k.blob(at, Vector3(r * 0.54, r * 0.48, r * 0.52), CREAM, 4, 8)
	k.blob(at + Vector3.UP * r * 0.32, Vector3(r, r * 0.56, r * 0.9), col, 6, 10)


static func _greens(k: MeshKit, at: Vector3) -> void:
	for i in 3:
		var a := i * TAU / 3.0
		var tip := at + Vector3(cos(a) * 0.072, 0.014 + 0.008 * i, sin(a) * 0.069)
		k.rod(at, tip, 0.013, 0.004, 6, LEAF.darkened(0.2))
		k.blob(tip, Vector3(0.033, 0.015, 0.040), LEAF.lightened(0.09 * i), 5, 9)


static func _prawn(k: MeshKit, at: Vector3, col: Color, angle: float, size: float) -> void:
	for i in 6:
		var a := angle + i * 0.47
		var r := (0.046 + i * 0.003) * size
		var where := at + Vector3(cos(a), 0.14 + sin(i * 0.6) * 0.19, sin(a)) * r
		k.blob(where, Vector3(0.036, 0.031, 0.044) * size * (1.15 - i * 0.10), col.lightened(0.13 * (i % 2)), 5, 8)
