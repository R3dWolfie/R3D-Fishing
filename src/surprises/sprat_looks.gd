class_name SpratLooks
## A small dark cloud, an umbrella held the wrong way up, and a sprat made of wood.

const CLOUD := Color("8d99ad")
const STAND := 0.20


static func shapes() -> Dictionary:
	return {"sprat cloud": cloud(), "sprat umbrella": umbrella(), "wooden sprat": wooden(), "weather sprat": OddThings.shape("odd_sprat"), "falling sprat": sprat(), "sprat splash": crown()}


## About twenty metres long, its flat side down at y 0, dark below and pale on top.
static func cloud() -> ArrayMesh:
	return OddLooks.made("sprat cloud", func(s: Soft) -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 4
		for i in 34:
			var a := i * 2.4
			var r := sqrt(i / 34.0)
			var big := lerpf(3.4, 1.7, r) * rng.randf_range(0.85, 1.15)
			s.ball(Vector3(sin(a) * r * 9.0, big * 0.42 + (1.0 - r) * 1.3, cos(a) * r * 5.4), Vector3(big * 1.15, big * 0.80, big), CLOUD, Basis.IDENTITY, 10)
		for i in s.verts.size():
			# Flat below, like clouds are.
			if s.verts[i].y < 0.0:
				s.verts[i].y *= 0.30
				s.norms[i] = (s.norms[i] + Vector3.DOWN * 1.5).normalized()
			s.cols[i] = CLOUD.darkened(0.30).lerp(Color("dbe2ea"), smoothstep(-0.4, 5.2, s.verts[i].y)))


## A small sprat as one sees it for a second. It looks along -Z and is a good thirty centimetres long.
static func sprat() -> ArrayMesh:
	return OddLooks.made("falling sprat", func(s: Soft) -> void:
		var back := Color("5fa8c9")
		s.ball(Vector3(0, 0.004, -0.01), Vector3(0.032, 0.052, 0.135), back, Basis.IDENTITY, 8)
		s.ball(Vector3(0, -0.012, -0.012), Vector3(0.030, 0.044, 0.126), Color("e6f5f2"), Basis.IDENTITY, 8)
		for up: float in [-1.0, 1.0]:
			s.drop(Vector3(0, 0, 0.110), Vector3(0, 0.058 * up, 0.195), 0.020, 0.008, Color("7fb9d2"), true, Vector3.RIGHT)
		s.drop(Vector3(0, 0.042, 0.02), Vector3(0, 0.085, 0.05), 0.028, 0.007, Color("7fb9d2"), true, Vector3.RIGHT)
		for side: float in [-1.0, 1.0]:
			s.ball(Vector3(0.024 * side, 0.012, -0.092), Vector3(0.010, 0.021, 0.021), Color("f4d25a"), Basis.IDENTITY, 6)
			s.ball(Vector3(0.030 * side, 0.012, -0.093), Vector3(0.007, 0.015, 0.015), OddLooks.INK, Basis.IDENTITY, 5)
			s.ball(Vector3(0.036 * side, 0.018, -0.097), Vector3.ONE * 0.0045, OddLooks.shine(), Basis.IDENTITY, 4))


## What jumps up when one falls in, one metre wide and high: a ring and drops.
static func crown() -> ArrayMesh:
	return OddLooks.made("sprat splash", func(s: Soft) -> void:
		var white := Color(0.94, 1.0, 1.0, 1.0)
		s.ring(Vector3.ZERO, Vector2(1.0, 1.0), 0.06, white)
		for i in 9:
			var a := TAU * i / 9.0
			var high := 0.42 + 0.50 * fposmod(i * 0.37, 1.0)
			s.ball(Vector3(cos(a) * (0.7 + 0.4 * high), high, sin(a) * (0.7 + 0.4 * high)), Vector3(0.13, 0.17, 0.13) * (1.15 - 0.5 * high), white, Basis.IDENTITY, 6)
		s.ball(Vector3(0, 0.55, 0), Vector3(0.17, 0.28, 0.17), white, Basis.IDENTITY, 7))


## Held up by its handle at y 0, the cloth turned inside out like a bowl, and some sprats in it.
static func umbrella() -> ArrayMesh:
	return OddLooks.made("sprat umbrella", func(s: Soft) -> void:
		s.limb(Vector3(0, -0.10, 0), Vector3(0, 0.82, 0), 0.016, 0.014, OddLooks.DARK, true, 8)
		s.arc(Transform3D(Basis.IDENTITY, Vector3(0.045, -0.10, 0)), Vector2(0.045, 0.055), PI, TAU, 0.016, OddLooks.DARK, 7)
		var rows: Array = []
		for i in 9:
			var t := i / 8.0
			var line: Array[Vector3] = []
			for j in 32:
				var a := TAU * j / 32.0
				var rib := absf(cos(a * 4.0))
				var r := 0.66 * sin(t * 1.35) / sin(1.35) * (1.0 - 0.055 * t * (1.0 - rib))
				line.append(Vector3(cos(a) * r, 0.80 + 0.40 * pow(t, 1.9) + 0.02 * t * rib, sin(a) * r))
			rows.append(line)
		s.sheet(rows, func(_i: int, j: int) -> Color: return OddLooks.RED if (j / 4) % 2 == 0 else OddLooks.CREAM, Vector3(0, 1.4, 0), true, true)
		for i in 8:
			var a := TAU * i / 8.0
			s.ball(Vector3(cos(a) * 0.655, 1.215, sin(a) * 0.655), Vector3.ONE * 0.017, OddLooks.DARK, Basis.IDENTITY, 5))


## Painted by somebody who was in a hurry, with a string at its back. Lies on y 0 on its side, along Z.
static func wooden() -> ArrayMesh:
	return OddLooks.made("wooden sprat", func(s: Soft) -> void: _fish(s, Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3(0, 0.05, 0)), true))


static func _fish(s: Soft, to: Transform3D, string: bool) -> void:
	var from := s.verts.size()
	var body := Color("4fb0ae")
	s.ball(Vector3(0, 0, -0.01), Vector3(0.048, 0.078, 0.150), body, Basis.IDENTITY, 11)
	s.ball(Vector3(0, -0.018, -0.02), Vector3(0.044, 0.062, 0.125), OddLooks.CREAM, Basis.IDENTITY, 10)
	for i in 3:
		s.ball(Vector3(0, 0.012, 0.055 - 0.052 * i), Vector3([0.043, 0.0505, 0.048][i], [0.071, 0.081, 0.076][i], 0.013), OddLooks.MUSTARD, Basis.IDENTITY, 8)
	for up: float in [-1.0, 1.0]:
		s.drop(Vector3(0, 0, 0.125), Vector3(0, 0.082 * up, 0.225), 0.030, 0.012, OddLooks.RED, true, Vector3.RIGHT)
	s.drop(Vector3(0, 0.060, 0.03), Vector3(0, 0.125, 0.065), 0.040, 0.010, OddLooks.RED, true, Vector3.RIGHT)
	s.ball(Vector3(0, -0.004, -0.158), Vector3(0.022, 0.018, 0.018), OddLooks.RED, Basis.IDENTITY, 7)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(0.038 * side, 0.022, -0.100), Vector3(0.012, 0.024, 0.024), OddLooks.WHITE, Basis.IDENTITY, 7)
		s.ball(Vector3(0.047 * side, 0.022, -0.104), Vector3(0.007, 0.013, 0.013), OddLooks.INK, Basis.IDENTITY, 6)
	if string:
		var points: Array = []
		for i in 13:
			points.append(Vector3(0.030 * sin(i * 0.75), 0.070 + 0.021 * i, -0.02 + 0.030 * sin(i * 0.5)))
		s.chain(points, points.map(func(_one: Vector3) -> float: return 0.0055), func(_i: int) -> Color: return OddLooks.RED)
	for i in range(from, s.verts.size()):
		s.verts[i] = to * s.verts[i]
		s.norms[i] = to.basis * s.norms[i]


## On a little gallows, so it can turn its nose. For a table.
static func weather(s: Soft) -> void:
	TokenLooks.turn(s, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.092], [0.014, 0.098], [0.026, 0.086], [0.032, 0.0]], func(_i: int, _j: int) -> Color: return OddLooks.WOOD, 20)
	s.limb(Vector3(0.14, 0.01, 0) * Vector3(0.45, 1, 1), Vector3(0.063, 0.385, 0), 0.013, 0.012, OddLooks.DARK, true, 8)
	s.limb(Vector3(0.063, 0.385, 0), Vector3(-0.012, 0.395, 0), 0.012, 0.010, OddLooks.DARK, true, 8)
	s.limb(Vector3(-0.01, 0.392, 0), Vector3(-0.01, 0.285, 0), 0.004, 0.004, OddLooks.RED, true, 6)
	_fish(s, Transform3D(Basis(Vector3.UP, -PI * 0.5).scaled(Vector3.ONE * 0.92), Vector3(-0.01, 0.215, 0.0)), false)
