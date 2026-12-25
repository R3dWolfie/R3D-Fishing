class_name WhaleLooks
## A small whale, the breath of whales, and somebody's bath duck. They look along -Z.

const BACK := Color("4a7090")
const PALE := Color("e6eff2")
const TAIL := Vector3(0, 0.02, 0.98)            # where the fluke begins


static func shapes() -> Dictionary:
	return {"calf": calf(), "calf tail": fluke(), "calf fin": fin(), "whale breath": breath(), "bath duck": OddThings.shape("odd_duck")}


## Two metres of it, its middle at the origin.
static func calf() -> ArrayMesh:
	return OddLooks.made("calf", func(s: Soft) -> void:
		s.ball(Vector3(0, 0, -0.10), Vector3(0.60, 0.54, 0.92), BACK, Basis.IDENTITY, 17)
		s.chain([Vector3(0, 0.03, 0.40), Vector3(0, 0.05, 0.72), Vector3(0, 0.03, 0.98)], [0.40, 0.23, 0.11], func(_i: int) -> Color: return BACK)
		# Pale below, with a soft edge all along.
		for i in s.verts.size():
			var v := s.verts[i]
			var edge := -0.09 + 0.10 * v.z + 0.02 * sin(v.z * 9.0)
			s.cols[i] = PALE.lerp(BACK, smoothstep(edge - 0.10, edge + 0.07, v.y))
		for k in 7:
			# Folds under the chin.
			var a := (k - 3) * 0.30
			var fold: Array = []
			for j in 8:
				var z := -0.86 + 0.115 * j
				var r := sqrt(maxf(0.0, 1.0 - pow((z + 0.10) / 0.92, 2.0)))
				fold.append(Vector3(sin(a) * 0.605 * r, -cos(a) * 0.545 * r, z))
			s.chain(fold, fold.map(func(_one: Vector3) -> float: return 0.009), func(_i: int) -> Color: return Color("a9c0cb"))
		for side: float in [-1.0, 1.0]:
			s.ball(Vector3(0.405 * side, 0.035, -0.715), Vector3(0.082, 0.104, 0.050), OddLooks.INK, Basis(Vector3.UP, -0.62 * side), 10)
			s.ball(Vector3(0.405 * side + 0.020, 0.078, -0.768), Vector3.ONE * 0.027, OddLooks.shine(), Basis.IDENTITY, 6)
			s.ball(Vector3(0.468 * side, -0.120, -0.605), Vector3(0.070, 0.042, 0.050), OddLooks.PINK, Basis(Vector3.UP, -0.80 * side), 8)
			# A long mouth that turns up at the ends.
			var lip: Array = []
			for j in 7:
				var a := 0.075 * j
				lip.append(Vector3(sin(a) * 0.60 * side, -0.165 + 0.065 * pow(j / 6.0, 2.0), -0.10 - cos(a) * 0.885))
			s.chain(lip, lip.map(func(_one: Vector3) -> float: return 0.011), func(_i: int) -> Color: return BACK.darkened(0.45))
		s.ball(Vector3(0, 0.525, -0.28), Vector3(0.050, 0.020, 0.032), BACK.darkened(0.4), Basis.IDENTITY, 7)
		s.drop(Vector3(0, 0.36, 0.42), Vector3(0, 0.56, 0.62), 0.12, 0.035, BACK, true, Vector3.RIGHT)
		for i in 7:
			s.ball(Vector3(0.20 * sin(i * 2.4), 0.50 - 0.03 * (i % 3), -0.55 + 0.15 * i), Vector3(0.032, 0.012, 0.032), BACK.lightened(0.22), Basis.IDENTITY, 6))


## Its root at the origin, behind it along +Z.
static func fluke() -> ArrayMesh:
	return OddLooks.made("calf tail", func(s: Soft) -> void:
		s.ball(Vector3(0, 0, 0.02), Vector3(0.11, 0.09, 0.14), BACK, Basis.IDENTITY, 8)
		for side: float in [-1.0, 1.0]:
			s.drop(Vector3(0.02 * side, 0, 0.05), Vector3(0.46 * side, 0.02, 0.30), 0.17, 0.045, BACK, true, Vector3.UP))


## A flipper, the right one, its root at the origin.
static func fin() -> ArrayMesh:
	return OddLooks.made("calf fin", func(s: Soft) -> void: s.drop(Vector3(-0.06, 0, 0), Vector3(0.46, -0.12, 0.16), 0.15, 0.050, BACK.darkened(0.06), true, Vector3.UP))


## One puff of what a whale breathes out, one metre round. There are many of them in a breath.
static func breath() -> ArrayMesh:
	return OddLooks.made("whale breath", func(s: Soft) -> void: s.ball(Vector3.ZERO, Vector3.ONE * 0.5, Color(0.95, 1.0, 1.0), Basis.IDENTITY, 7))


static var _mist: StandardMaterial3D


static func mist() -> StandardMaterial3D:
	if _mist == null:
		_mist = StandardMaterial3D.new()
		_mist.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mist.albedo_color = Color(0.95, 1.0, 1.0, 0.80)
		_mist.roughness = 0.6
		_mist.render_priority = 2
	return _mist


## Yellow, with a bow. It has been in a whale. Stands on y 0 and looks along +Z.
static func duck(s: Soft) -> void:
	var yellow := Color("f6c83e")
	s.ball(Vector3(0, 0.085, -0.01), Vector3(0.115, 0.085, 0.140), yellow, Basis.IDENTITY, 12)
	s.drop(Vector3(0, 0.10, -0.10), Vector3(0, 0.175, -0.185), 0.055, 0.045, yellow, true)
	s.ball(Vector3(0, 0.215, 0.065), Vector3(0.080, 0.080, 0.080), yellow, Basis.IDENTITY, 11)
	s.ball(Vector3(0, 0.200, 0.145), Vector3(0.042, 0.017, 0.040), OddLooks.BEAK, Basis.IDENTITY, 8)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(0.050 * side, 0.232, 0.122), Vector3(0.012, 0.016, 0.010), OddLooks.INK, Basis(Vector3.UP, 0.6 * side), 7)
		s.ball(Vector3(0.053 * side, 0.238, 0.130), Vector3.ONE * 0.0045, OddLooks.shine(), Basis.IDENTITY, 5)
		s.ball(Vector3(0.108 * side, 0.095, -0.02), Vector3(0.022, 0.045, 0.080), yellow.darkened(0.07), Basis.IDENTITY, 8)
	s.bow(Vector3(0, 0.152, 0.130), 0.038, OddLooks.TEAL, Basis(Vector3.UP, PI))
