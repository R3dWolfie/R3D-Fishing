class_name AnimalModels
## Timber, straw, stones and the soft shapes that live among them.

const OAK := Color("b57849")
const PALE := Color("e8b678")
const DARK := Color("573c34")
const STRAW := Color("eab458")
const CREAM := Color("fff0c9")
const LEAF := Color("748859")
const MOSS := Color("a2ac65")
const TIDE := Color("397f86")
const TILE := Color("588d81")
const INK := Color("302630")
const BLUSH := Color("e99573")
const GOLD := Color("efad5a")
const FOOT := Color("e28c50")
const DUCK_COATS := [Color("fff2d9"), Color("bd8c68"), Color("759587"), Color("cfb4a3"), Color("e9cd93"), Color("7c8387")]
const CHICK_COATS := [Color("ffd979"), Color("f4bc65"), Color("e5ad63"), Color("ecd199"), Color("ffe093"), Color("dcb77d")]

static var _cache := {}


static func mesh(tag: String, make: Callable, parts := false) -> ArrayMesh:
	if not _cache.has(tag):
		var k := MeshKit.new()
		k.parts = parts
		make.call(k)
		_cache[tag] = k.commit()
	return _cache[tag]


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"duck_house": _house(k)
		"otter_den": _den(k)
		"bee_hive": _skep(k)
		"bee_house": BeeHouse.build(k, 0, 0)
		"wax_lily": _lily(k)
		"wax_lantern": _lantern(k)
		_: return false
	return true


static func _rounded(k: MeshKit, at: Vector3, size: Vector3, c: Color, turn := Basis.IDENTITY) -> void:
	Homely._soft(k, at, size, minf(0.045, minf(size.x, minf(size.y, size.z)) * 0.43), c, turn)


static func _ring(k: MeshKit, at: Vector3, radius: float, band: float, color: Color, turn := Basis.IDENTITY) -> void:
	Homely._hoop(k, at, radius, band, color, turn, 24)


static func _blob(k: MeshKit, at: Vector3, size: Vector3, color: Color, under := Color.TRANSPARENT) -> void:
	var first := k.verts.size()
	var large := maxf(size.x, maxf(size.y, size.z)) >= 0.10
	k.blob(at, size, color, 7 if large else 5, 12 if large else 8, 0.0, null, under)
	for i in range(first, k.verts.size()):
		var rounded := ((k.verts[i] - at) / (size * size)).normalized()
		k.norms[i] = k.norms[i].lerp(rounded, 0.72).normalized()


static func _path(k: MeshKit, points: Array[Vector3], r: float, color: Color) -> void:
	Homely._path(k, points, r, color)


static func _house(k: MeshKit) -> void:
	_blob(k, Vector3(0, 0.23, -0.26), Vector3(0.91, 0.22, 0.82), OAK)
	_blob(k, Vector3(0, 0.362, -0.17), Vector3(0.79, 0.095, 0.77), STRAW.darkened(0.24))
	for x: float in [-0.60, 0.60]:
		for z: float in [-0.56, 0.21]:
			_blob(k, Vector3(x, 0.125, z), Vector3(0.14, 0.15, 0.14), Color("9a8676"))
	var pivot := Vector3(0, 0.39, -0.15)
	for i in 15:
		var a := (i + 0.5) * PI / 15.0
		var arc := Vector3(cos(a), sin(a), 0)
		var center := pivot + arc * 0.79
		var turn := Basis(Vector3.BACK, a - PI / 2.0)
		var trim := [OAK, PALE.darkened(0.12), Color("c68a60")][i % 3] as Color
		_rounded(k, center, Vector3(0.164, 0.15, 1.43), trim, turn)
		_rounded(k, center - Vector3.BACK * 0.592 + arc * 0.024, Vector3(0.173, 0.17, 0.16), PALE, turn)
		_rounded(k, center + Vector3.BACK * 0.53 + arc * 0.041, Vector3(0.183, 0.18, 0.17), PALE.lightened(0.10), turn)
		for z: float in [-0.68, 0.35]:
			_blob(k, center + arc * 0.115 + Vector3.BACK * z, Vector3.ONE * 0.032, DARK)
	for i in 11:
		var x := (i - 5) * 0.134
		var top := 0.39 + sqrt(maxf(0.0, 0.72 * 0.72 - x * x))
		_rounded(k, Vector3(x, (top + 0.34) * 0.5, -0.82), Vector3(0.132, top - 0.34, 0.12), OAK.lightened(0.045 * (i % 3)))
	for j in 5:
		for i in 15:
			var a := (i + 0.5 * (j % 2)) * 0.167 + 0.39
			var arc := Vector3(cos(a), sin(a), 0)
			var roof := pivot + arc * (0.94 + 0.015 * (j % 2)) + Vector3.BACK * (-0.79 + j * 0.324)
			_rounded(k, roof, Vector3(0.162, 0.095, 0.43), TILE.lightened(0.045 * ((i + j) % 4)), Basis(Vector3.BACK, a - PI / 2.0) * Basis(Vector3.RIGHT, -0.065))
	_blob(k, Vector3(0, 1.43, -0.15), Vector3(0.095, 0.095, 0.91), Color("86ab91"))
	for s: float in [-1.0, 1.0]:
		_blob(k, Vector3(s * 0.60, 0.52, 0.53), Vector3(0.15, 0.14, 0.085), DARK)
		_blob(k, Vector3(s * 0.60, 0.53, 0.586), Vector3(0.127, 0.116, 0.045), GOLD)
		_blob(k, Vector3(s * 0.60, 0.53, 0.616), Vector3(0.093, 0.083, 0.031), Color("a9c0ac"))
		k.rod(Vector3(s * 0.681, 0.532, 0.648), Vector3(s * 0.519, 0.532, 0.648), 0.012, 0.012, 5, PALE)
	var ramp := Basis(Vector3.RIGHT, 0.34)
	for i in 6:
		var at := Vector3(0, 0.335 - i * 0.050, 0.57 + i * 0.134)
		_rounded(k, at, Vector3(0.69 - i * 0.025, 0.078, 0.151), PALE.lightened(0.045 * (i % 3)), ramp)
		for s: float in [-1.0, 1.0]:
			_blob(k, at + Vector3(s * 0.235, 0.044, 0.018), Vector3(0.019, 0.012, 0.021), OAK)
	for side: float in [-1.0, 1.0]:
		_path(k, [Vector3(side * 0.40, 0.44, 0.51), Vector3(side * 0.37, 0.35, 0.79), Vector3(side * 0.30, 0.15, 1.17)], 0.036, OAK)
	nest(k, Vector3(0.46, 0.33, 0.32), 0.24)
	_blob(k, Vector3(0, 1.20, 0.70), Vector3(0.185, 0.096, 0.051), PALE)
	for i in 3:
		_blob(k, Vector3((i - 1) * 0.059, 1.222 - float(i == 1) * 0.01, 0.744), Vector3(0.025, 0.031, 0.013), CREAM)


static func nest(k: MeshKit, at: Vector3, r: float) -> void:
	_blob(k, at, Vector3(r, r * 0.37, r * 0.88), STRAW.darkened(0.31))
	for i in 22:
		var a := i * 2.4
		var stem := at + Vector3(cos(a) * r * 0.88, 0.045 + 0.019 * (i % 3), sin(a) * r * 0.79)
		var tip := stem + Vector3(sin(a) * r * 0.57, 0.022, -cos(a) * r * 0.60)
		k.rod(stem, tip, 0.016, 0.004, 5, STRAW.lightened(0.055 * (i % 4)))


static func _den(k: MeshKit) -> void:
	_blob(k, Vector3(0, 0.024, 0.02), Vector3(1.37, 0.119, 1.31), Color("767765"))
	for i in 13:
		var a := i * PI / 12.0
		var pos := Vector3(cos(a) * 0.83, 0.26 + sin(a) * 0.69, -0.62 - 0.16 * sin(a))
		var stone := Color("8a8587").lerp(Color("b7a59f"), float((i * 3) % 7) * 0.135)
		_blob(k, pos, Vector3(0.31 + 0.08 * sin(i * 2.3), 0.28 + 0.07 * sin(i * 4.22), 0.36), stone, Color("6e7279"))
		if i % 3 != 1:
			_blob(k, pos + Vector3(0, 0.186, -0.06), Vector3(0.32, 0.16 + 0.02 * (i % 3), 0.29), LEAF.lerp(MOSS, float(i % 3) * 0.3))
			for j in 3:
				var sprout := pos + Vector3((j - 1) * 0.15, 0.26 + sin(j * 1.64) * 0.04, -0.08)
				k.rod(sprout, sprout + Vector3(0.04 * (j - 1), 0.13, 0.03), 0.016, 0.004, 5, LEAF.lightened(j * 0.09))
	_blob(k, Vector3(0, 0.48, -1.00), Vector3(0.76, 0.54, 0.24), Color("625657"))
	_blob(k, Vector3(0, 0.22, -0.66), Vector3(0.64, 0.11, 0.46), Color("bd936c"))
	for i in 15:
		var a := i * TAU / 15.0
		var rim := AnimalMotion.DEN_WATER + Vector3(cos(a) * 0.97, 0.022 * (i % 3), sin(a) * 0.60)
		var stone := Color("b6a39a").lerp(Color("7d7d83"), 0.15 * (i % 5))
		_blob(k, rim, Vector3(0.31, 0.109 + 0.02 * (i % 2), 0.20), stone)
		if i % 5 == 0:
			_blob(k, rim + Vector3.UP * 0.087, Vector3(0.245, 0.05, 0.143), MOSS)
	for i in 4:
		var at := Vector3(-0.46 + i * 0.27, 0.182, -0.38 + sin(i * 1.4) * 0.06)
		_blob(k, at, Vector3(0.10, 0.037, 0.065), CREAM.darkened(0.10))
	for s: float in [-1.0, 1.0]:
		for i in 5:
			var at := Vector3(s * (0.91 + 0.066 * i), 0.33 + 0.033 * (i % 2), -0.69 + 0.105 * i)
			k.rod(at, at + Vector3(s * 0.16, 0.28 + 0.027 * i, 0.10), 0.028, 0.008, 6, LEAF.lightened(i * 0.048))
	_blob(k, Vector3(-0.91, 0.24, 0.47), Vector3(0.25, 0.11, 0.22), Color("7c6759"))
	_blob(k, Vector3(0.76, 0.30, 0.37), Vector3(0.23, 0.055, 0.17), Color("aa825c"))
	_ring(k, Vector3(0.76, 0.329, 0.37), 0.145, 0.018, PALE.darkened(0.17))


static func _skep(k: MeshKit) -> void:
	for x: float in [-0.46, 0.46]:
		for z: float in [-0.34, 0.34]:
			_path(k, [Vector3(x * 1.08, 0.035, z * 1.08), Vector3(x, 0.62, z), Vector3(x * 0.94, 1.64, z * 1.12)], 0.047, DARK.lerp(OAK, 0.66))
			_blob(k, Vector3(x * 1.08, 0.042, z * 1.08), Vector3(0.093, 0.06, 0.089), Color("84766e"))
		_rounded(k, Vector3(x, 0.41, 0), Vector3(0.085, 0.088, 0.73), OAK)
	for z: float in [-0.32, 0.32]:
		_rounded(k, Vector3(0, 0.38, z), Vector3(1.03, 0.079, 0.084), OAK)
	_blob(k, Vector3(0, 0.65, 0), Vector3(0.63, 0.093, 0.49), OAK, DARK)
	for i in 10:
		var y := 0.735 + 0.077 * i
		var r := (0.477 + sin(i * 0.31) * 0.058) * sqrt(maxf(0.0, 1.0 - pow(i / 10.7, 2.6)))
		_ring(k, Vector3(0, y, 0), r, 0.062, STRAW.lerp(GOLD.darkened(0.19), 0.16 * (i % 4)))
		for j in 18:
			var a := j * TAU / 18.0 + i * 0.23
			var side := Vector3(cos(a), 0, sin(a))
			var at := Vector3(0, y, 0) + side * (r + 0.042)
			k.rod(at - Vector3.UP * 0.026, at + Vector3.UP * 0.038 + Vector3(-side.z, 0, side.x) * 0.018, 0.009, 0.004, 4, PALE.darkened(0.18))
	_blob(k, Vector3(0, 1.437, 0), Vector3(0.11, 0.073, 0.11), PALE)
	_blob(k, Vector3(0, 0.865, 0.558), Vector3(0.147, 0.126, 0.034), PALE)
	_blob(k, Vector3(0, 0.873, 0.587), Vector3(0.111, 0.082, 0.018), DARK.darkened(0.48))
	_rounded(k, Vector3(0, 0.774, 0.589), Vector3(0.34, 0.057, 0.195), PALE)
	for side: float in [-1.0, 1.0]:
		var tilt := Basis(Vector3.BACK, side * -0.33)
		for i in 7:
			var at := Vector3(side * 0.316, 1.70, -0.59 + i * 0.184)
			_rounded(k, at, Vector3(0.72, 0.093, 0.197), TILE.lightened(0.035 * (i % 4)), tilt)
		for z: float in [-0.68, 0.68]:
			k.rod(Vector3(0, 1.814, z), Vector3(side * 0.702, 1.59, z), 0.051, 0.037, 8, PALE)
	k.rod(Vector3(0, 1.83, -0.69), Vector3(0, 1.83, 0.69), 0.053, 0.053, 9, Color("719e8f"))
	for i in 3:
		_blob(k, Vector3((i - 1) * 0.124, 0.667, 0.432), Vector3(0.047, 0.027, 0.023), DARK)


static func _lily(k: MeshKit) -> void:
	_blob(k, Vector3(0, 0.023, 0), Vector3(0.34, 0.066, 0.34), TIDE)
	for i in 9:
		var a := i * TAU / 9.0
		var r := Vector3(cos(a), 0, sin(a))
		_blob(k, r * 0.238 + Vector3.UP * 0.084, Vector3(0.115, 0.052, 0.112), TILE.lightened(0.05 * (i % 3)))
		_blob(k, r * 0.147 + Vector3.UP * 0.126, Vector3(0.081, 0.056, 0.080), BLUSH.lightened(0.06 * (i % 4)))
	_blob(k, Vector3.UP * 0.13, Vector3(0.106, 0.056, 0.106), CREAM)
	_blob(k, Vector3.UP * 0.165, Vector3(0.019, 0.023, 0.019), DARK)


static func _lantern(k: MeshKit) -> void:
	_blob(k, Vector3.UP * 0.074, Vector3(0.312, 0.078, 0.289), Color("967052"))
	_ring(k, Vector3.UP * 0.102, 0.264, 0.034, COLOR_BRASS)
	_ring(k, Vector3.UP * 0.50, 0.222, 0.028, COLOR_BRASS)
	for i in 6:
		var a := i * TAU / 6.0
		var r := Vector3(cos(a), 0, sin(a))
		_path(k, [r * 0.253 + Vector3.UP * 0.1, r * 0.273 + Vector3.UP * 0.31, r * 0.223 + Vector3.UP * 0.5], 0.019, COLOR_BRASS)
	_blob(k, Vector3.UP * 0.515, Vector3(0.238, 0.09, 0.238), COLOR_BRASS)
	_ring(k, Vector3.UP * 0.644, 0.087, 0.015, COLOR_BRASS, Basis(Vector3.RIGHT, PI * 0.5))
	for i in 3:
		var at := wax_wick("wax_lantern", i)
		_blob(k, Vector3(at.x, 0.142, at.z), Vector3(0.056, at.y - 0.150, 0.055), CREAM.darkened(0.03 * i))
		_blob(k, at - Vector3.UP * 0.027, Vector3(0.008, 0.023, 0.008), DARK)


static func lantern_glass(k: MeshKit) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		var x := Vector3(cos(a), 0, sin(a))
		var z := Vector3(cos(b), 0, sin(b))
		var foot := Vector3.UP * 0.111
		var mid := Vector3.UP * 0.29
		var rim := Vector3.UP * 0.487
		k.quad_out(foot + x * 0.245, foot + z * 0.245, mid + z * 0.263, mid + x * 0.263, CREAM, mid)
		k.quad_out(mid + x * 0.263, mid + z * 0.263, rim + z * 0.213, rim + x * 0.213, CREAM, mid)


const COLOR_BRASS := Color("b78250")


static func wax_wick(kind: String, i: int) -> Vector3:
	if kind == "wax_lily":
		return Vector3.UP * 0.18
	return Vector3((i - 1) * 0.136, 0.243 + 0.065 * (i % 2), -0.014 + 0.081 * (i % 2))


static func fire(k: MeshKit, kind: String) -> void:
	for i in (1 if kind == "wax_lily" else 3):
		var at := wax_wick(kind, i)
		k.part = 0.1
		k.away = at
		_blob(k, at + Vector3.UP * 0.043, Vector3(0.033, 0.058, 0.028), MeshKit.glow(Color("ffb451"), 0.80))
		_blob(k, at + Vector3.UP * 0.034, Vector3(0.016, 0.038, 0.016), MeshKit.glow(Color("fff0b4"), 0.95))


static func pool(k: MeshKit) -> void:
	var at := AnimalMotion.DEN_WATER
	for i in 32:
		var a := i * TAU / 32.0
		var b := (i + 1) * TAU / 32.0
		var x := Vector3(cos(a) * 0.98, 0, sin(a) * 0.61)
		var y := Vector3(cos(b) * 0.98, 0, sin(b) * 0.61)
		for j in 4:
			var tint := Color("467e89").lerp(Color("85b3a8"), 0.19 * j + 0.024 * (i % 4))
			k.quad_out(at + x * (j / 4.0), at + x * ((j + 1) / 4.0), at + y * ((j + 1) / 4.0), at + y * (j / 4.0), tint, at + Vector3.DOWN)


static func reed(k: MeshKit) -> void:
	nest(k, Vector3(0, 0.12, -0.025), 0.23)
	for i in 2:
		_blob(k, Vector3((i - 0.5) * 0.13, 0.20, 0.04 - i * 0.08), Vector3(0.081, 0.109, 0.076), CREAM)
	for i in 15:
		var a := i * 2.399
		var side := Vector3(cos(a), 0, sin(a))
		var at := side * (0.16 + 0.018 * (i % 6))
		var top := at + side * 0.12 + Vector3.UP * (0.37 + (i % 7) * 0.061)
		k.rod(at, top, 0.020, 0.007, 5, LEAF.lightened(0.054 * (i % 5)))
		if i % 3 == 1:
			k.rod(top - Vector3.UP * 0.087, top + Vector3.UP * 0.063, 0.023, 0.021, 6, OAK)
		elif i % 3 == 0:
			_blob(k, at + Vector3.UP * 0.21 + side * 0.08, Vector3(0.040, 0.145, 0.031), MOSS)


static func item(k: MeshKit, id: String) -> bool:
	match id:
		"animal_basket":
			nest(k, Vector3.DOWN * 0.26, 0.34)
			_blob(k, Vector3(0, -0.16, 0), Vector3(0.30, 0.14, 0.26), PALE)
			_ring(k, Vector3(0, -0.11, 0), 0.278, 0.052, STRAW)
			_ring(k, Vector3(0, -0.03, 0), 0.284, 0.044, PALE)
			_ring(k, Vector3(0, 0.06, 0), 0.261, 0.035, Color("6fa69b"))
			_ring(k, Vector3(0, 0.15, 0), 0.224, 0.030, OAK, Basis(Vector3.RIGHT, PI * 0.5))
			for x: float in [-0.07, 0.07]:
				_blob(k, Vector3(x, 0.077, 0.218), Vector3(0.052, 0.06, 0.036), Color("b07e52"))
		"smoke_pot":
			_blob(k, Vector3(0, -0.11, 0), Vector3(0.265, 0.275, 0.265), TILE, Color("46656a"))
			_ring(k, Vector3(0, 0.028, 0), 0.239, 0.035, COLOR_BRASS)
			_blob(k, Vector3(0, 0.138, 0), Vector3(0.18, 0.091, 0.176), COLOR_BRASS)
			_path(k, [Vector3(0, 0.144, 0), Vector3(0, 0.24, 0.037), Vector3(0, 0.28, 0.17)], 0.056, COLOR_BRASS)
			_blob(k, Vector3(0, 0.28, 0.204), Vector3(0.036, 0.036, 0.017), DARK)
			_ring(k, Vector3(0.223, -0.041, -0.07), 0.161, 0.03, OAK, Basis(Vector3.FORWARD, PI * 0.5))
		_: return false
	return true


static func duck(k: MeshKit, palette: int, chick: bool) -> void:
	var coat: Color = CHICK_COATS[palette] if chick else DUCK_COATS[palette]
	var lower := coat.lightened(0.13)
	var cap := coat.darkened(0.15 if chick else 0.23)
	_blob(k, Vector3(0, 0.34, -0.055), Vector3(0.238, 0.214, 0.333), coat, lower)
	_blob(k, Vector3(0, 0.362, 0.124), Vector3(0.197, 0.199, 0.20), lower)
	_blob(k, Vector3(0, 0.421, -0.316), Vector3(0.118, 0.085, 0.143), cap)
	for s: float in [-1.0, 1.0]:
		k.part = 0.40
		k.away = Vector3(s * 0.11, 0.13, 0.0)
		_blob(k, Vector3(s * 0.11, 0.100, 0.004), Vector3(0.032, 0.091, 0.036), FOOT)
		_blob(k, Vector3(s * 0.119, 0.033, 0.053), Vector3(0.072, 0.032, 0.108), GOLD)
		k.part = 0.60
		k.away = Vector3(s * 0.19, 0.365, 0.061)
		_blob(k, Vector3(s * 0.204, 0.358, -0.104), Vector3(0.084, 0.115, 0.20), cap, coat)
		for i in 3:
			_blob(k, Vector3(s * (0.247 - i * 0.009), 0.332 + i * 0.027, -0.16 - i * 0.022), Vector3(0.035, 0.036, 0.128), cap.lightened(0.12 + 0.035 * i))
	k.part = 0.20
	k.away = Vector3(0, 0.405, 0.137)
	_blob(k, Vector3(0, 0.452, 0.154), Vector3(0.151, 0.151, 0.15), coat)
	_blob(k, Vector3(0, 0.581, 0.177), Vector3(0.183, 0.155, 0.187), coat, lower)
	_blob(k, Vector3(0, 0.515, 0.347), Vector3(0.107, 0.048, 0.121), FOOT)
	_blob(k, Vector3(0, 0.536, 0.362), Vector3(0.112, 0.042, 0.107), GOLD)
	for s: float in [-1.0, 1.0]:
		_blob(k, Vector3(s * 0.151, 0.55, 0.276), Vector3(0.027, 0.032, 0.049), BLUSH.lerp(coat, 0.26))
		k.part = 0.23
		_blob(k, Vector3(s * 0.142, 0.615, 0.283), Vector3(0.035, 0.041, 0.035), INK)
		_blob(k, Vector3(s * 0.150, 0.629, 0.309), Vector3(0.013, 0.013, 0.011), Color.WHITE)
		k.part = 0.20
		_blob(k, Vector3(s * 0.040, 0.569, 0.387), Vector3(0.009, 0.006, 0.010), FOOT.darkened(0.24))
	if chick:
		for i in 3:
			_blob(k, Vector3((i - 1) * 0.041, 0.710 + (i % 2) * 0.018, 0.125 - i * 0.012), Vector3(0.047, 0.066, 0.054), coat.lightened(0.089 * (i % 2)))


static func otter(k: MeshKit) -> void:
	var fur := Color("aa755c")
	var toast := Color("c9916a")
	var belly := Color("efd2a5")
	_blob(k, Vector3(0, 0.240, -0.074), Vector3(0.241, 0.225, 0.43), fur, toast)
	_blob(k, Vector3(0, 0.082, -0.063), Vector3(0.192, 0.085, 0.345), belly)
	k.part = 0.80
	k.away = Vector3(0, 0.169, -0.32)
	for i in 8:
		var f := i / 7.0
		_blob(k, Vector3(0.23 * f * f, 0.174 + f * 0.15, -0.39 - f * 0.44), Vector3(0.134 - f * 0.090, 0.104 - f * 0.062, 0.142 - f * 0.048), fur.lerp(Color("805749"), f))
	for s: float in [-1.0, 1.0]:
		k.part = 0.40
		k.away = Vector3(s * 0.165, 0.17, -0.25)
		_blob(k, Vector3(s * 0.176, 0.12, -0.31), Vector3(0.103, 0.093, 0.159), fur.darkened(0.11))
		k.part = 0.60
		k.away = Vector3(s * 0.097, 0.166, 0.255)
		_blob(k, Vector3(s * 0.169, 0.092, 0.199), Vector3(0.075, 0.082, 0.126), fur.darkened(0.09))
		for j in 3:
			_blob(k, Vector3(s * 0.16 + (j - 1) * 0.026, 0.077, 0.29), Vector3(0.019, 0.023, 0.028), toast)
	k.part = 0.20
	k.away = Vector3(0, 0.29, 0.171)
	_blob(k, Vector3(0, 0.338, 0.288), Vector3(0.220, 0.179, 0.210), fur, toast)
	_blob(k, Vector3(0, 0.253, 0.396), Vector3(0.163, 0.10, 0.13), belly)
	for s: float in [-1.0, 1.0]:
		_blob(k, Vector3(s * 0.175, 0.452, 0.238), Vector3(0.086, 0.083, 0.061), fur)
		_blob(k, Vector3(s * 0.177, 0.452, 0.282), Vector3(0.050, 0.050, 0.027), BLUSH)
		_blob(k, Vector3(s * 0.067, 0.292, 0.454), Vector3(0.086, 0.078, 0.071), CREAM)
		_blob(k, Vector3(s * 0.145, 0.305, 0.422), Vector3(0.046, 0.038, 0.032), BLUSH.lightened(0.07))
		k.part = 0.23
		_blob(k, Vector3(s * 0.112, 0.383, 0.445), Vector3(0.036, 0.043, 0.033), INK)
		_blob(k, Vector3(s * 0.123, 0.398, 0.469), Vector3(0.013, 0.013, 0.011), Color.WHITE)
		k.part = 0.20
		for i in 3:
			var at := Vector3(s * 0.098, 0.296 - i * 0.018, 0.489 - i * 0.007)
			k.rod(at, at + Vector3(s * (0.10 + i * 0.012), (1 - i) * 0.032, 0.029 - i * 0.013), 0.005, 0.0015, 5, CREAM.darkened(0.11))
	_blob(k, Vector3(0, 0.331, 0.514), Vector3(0.068, 0.04, 0.032), INK)
	k.part = 0.90
	k.away = Vector3(0, 0.041, 0.098)
	_blob(k, k.away, Vector3(0.066, 0.033, 0.094), Color("5d506e"))
	_blob(k, k.away + Vector3.DOWN * 0.021, Vector3(0.056, 0.019, 0.079), Color("958098"))
	for i in 5:
		var from := k.away + Vector3((i - 2) * 0.014, -0.038, -0.021)
		k.rod(from, from + Vector3((i - 2) * 0.013, 0.004, 0.058), 0.004, 0.002, 4, Color("b79aab"))


static func smoke(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.074, 0.045, 0.051), Color("c5b1a9"), 5, 9)
	k.blob(Vector3(0.050, 0.007, 0), Vector3(0.054, 0.051, 0.053), Color("d1c1b7"), 5, 9)


static func bee(k: MeshKit) -> void:
	k.part = 0.0
	_blob(k, Vector3(0, 0, -0.020), Vector3(0.040, 0.034, 0.070), GOLD)
	_blob(k, Vector3(0, 0, -0.046), Vector3(0.036, 0.035, 0.023), DARK)
	_blob(k, Vector3(0, 0, -0.003), Vector3(0.041, 0.036, 0.017), DARK)
	_blob(k, Vector3(0, 0.005, 0.043), Vector3(0.033, 0.031, 0.035), STRAW)
	for s: float in [-1.0, 1.0]:
		k.part = 0.5
		k.away = Vector3(s * 0.015, 0.025, 0.005)
		_blob(k, Vector3(s * 0.055, 0.036, -0.014), Vector3(0.053, 0.010, 0.033), Color("e7efcd"))
		k.part = 0.0
		_blob(k, Vector3(s * 0.022, 0.012, 0.066), Vector3.ONE * 0.010, INK)
