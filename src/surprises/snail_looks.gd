class_name SnailLooks
## A snail as big as a dog, the one who waits for it, and what's in the parcel. They look along -Z
## and stand on the ground at y 0.

const SKINS := [Color("e8c08f"), Color("e9b7a6")]
const COILS := [[Color("c9714a"), Color("f3d9a4")], [Color("9b7fb8"), Color("f6dfe6")]]
const PAPER := Color("c99b66")
const STRING := Color("fdf3dc")
const MIDDLE := Vector3(0, 0.485, 0.115)           # of the shell
const FEELER := Vector3(0.082, 0.435, -0.515)      # where the right one starts


static func shapes() -> Dictionary:
	return {"snail": body_in(SKINS[0]), "snail shell": shell_in(COILS[0]), "snail string": string(), "snail feeler": feeler_in(SKINS[0]), "snail parcel": parcel(), "snail parcel open": opened(), "snail bow": bow(), "snail heart": heart()}


## A whole snail under `on`, with its feet at the origin, looking along -Z: a good metre long. `skin` is
## its own colour, `coil` the shell's and the line's on it. Comes back in parts, so they can move:
## body and shell are meshes, feelers has the left and the right one (scale.y pulls them in).
static func snail(on: Node3D, skin: Color, coil: Array, far := 110.0) -> Dictionary:
	var out := {"body": Surprise.mesh(on, body_in(skin), Vector3.ZERO, far), "shell": Surprise.mesh(on, shell_in(coil), Vector3.ZERO, far * 1.2), "feelers": []}
	for side: float in [-1.0, 1.0]:
		out.feelers.append(Surprise.mesh(on, feeler_in(skin), FEELER * Vector3(side, 1, 1), far * 0.5))
	return out


static func body_in(skin: Color) -> ArrayMesh:
	return OddLooks.made("snail body%s" % skin.to_html(), func(s: Soft) -> void:
		var pale := skin.lightened(0.28)
		# The foot: wide in the middle, thin at the end, with a pale hem that ripples.
		var spots: Array = []
		for i in 15:
			var t := i / 14.0
			var z := lerpf(-0.47, 0.70, t)
			var wide := 0.205 * pow(sin(PI * clampf(t * 0.86 + 0.13, 0.0, 1.0)), 0.7) + 0.012
			spots.append([z, wide, 0.115 * (1.0 - 0.72 * t) + 0.018])
		for one: Array in spots:
			s.ball(Vector3(0, float(one[2]) * 0.72, one[0]), Vector3(one[1], one[2], 0.105), skin, Basis.IDENTITY, 8)
			s.ball(Vector3(0, 0.018, one[0]), Vector3(float(one[1]) + 0.032, 0.022, 0.095), pale, Basis.IDENTITY, 7)
		# Up to the neck and the head.
		s.chain([Vector3(0, 0.12, -0.30), Vector3(0, 0.20, -0.42), Vector3(0, 0.30, -0.49)], [0.150, 0.140, 0.135], func(_i: int) -> Color: return skin)
		s.ball(Vector3(0, 0.345, -0.530), Vector3(0.158, 0.142, 0.150), skin, Basis.IDENTITY, 11)
		s.ball(Vector3(0, 0.300, -0.605), Vector3(0.098, 0.074, 0.074), pale, Basis.IDENTITY, 8)
		for side: float in [-1.0, 1.0]:
			s.ball(Vector3(0.112 * side, 0.318, -0.608), Vector3(0.036, 0.026, 0.026), OddLooks.PINK, Basis(Vector3.UP, -0.7 * side), 6)
		# Only a small smile. Anything more of a mouth looks like a beak.
		s.arc(Transform3D(Basis(Vector3.RIGHT, 0.16), Vector3(0, 0.312, -0.676)), Vector2(0.034, 0.024), PI * 1.10, PI * 1.90, 0.0060, OddLooks.INK.lerp(OddLooks.PINK, 0.2), 8))


## Rolled up from the inside out, with a pale line all the way round.
static func shell_in(coil: Array) -> ArrayMesh:
	return OddLooks.made("snail shell%s%s" % [coil[0].to_html(), coil[1].to_html()], func(s: Soft) -> void: _coil(s, MIDDLE, 1.0, coil))


## The string that holds the parcel: it goes round the shell, close to it.
static func string() -> ArrayMesh:
	return OddLooks.made("snail string", func(s: Soft) -> void:
		for x: float in [-0.085, 0.085]:
			var points: Array = []
			for i in 30:
				var t := lerpf(0.52, 1.0, i / 29.0)
				var turn := t * TURNS_ + START
				points.append(MIDDLE + Vector3(x, 0, 0) + Vector3(0, -cos(turn), -sin(turn)) * (_out(t) + _thick(t) * 0.97))
			s.chain(points, points.map(func(_one: Vector3) -> float: return 0.0095), func(_i: int) -> Color: return STRING))


const TURNS_ := 2.35 * TAU
const START := 0.10


static func _out(t: float) -> float:
	return 0.292 * pow(t, 1.25)


static func _thick(t: float) -> float:
	return 0.034 + 0.122 * pow(t, 1.35)


static func _coil(s: Soft, middle: Vector3, big: float, paint: Array) -> void:
	const STEPS := 84
	for i in STEPS + 1:
		var t := float(i) / STEPS
		var turn := t * TURNS_ + START
		var out := _out(t) * big
		var thick := _thick(t) * big
		var wide := thick * lerpf(2.1, 1.36, t)
		var at := middle + Vector3(0, -cos(turn), -sin(turn)) * out
		var along := Vector3(0, sin(turn), -cos(turn))
		var tone: Color = (paint[0] as Color).lerp(paint[1], 0.45 * (1.0 - t)).darkened(0.07 * float(i % 9 in [0, 1]))
		s.ball(at, Vector3(wide, thick, thick * 0.60), tone, Basis(Quaternion(Vector3.BACK, along)), 9 if t > 0.4 else 7)
		for side: float in [-1.0, 1.0]:
			s.ball(at + Vector3(wide * 0.90 * side, 0, 0) + (at - middle).normalized() * thick * 0.30, Vector3(thick * 0.20, thick * 0.30, thick * 0.50), paint[1], Basis(Quaternion(Vector3.BACK, along)), 5)


## One long feeler with an eye on its end, its root at the origin.
static func feeler_in(skin: Color) -> ArrayMesh:
	return OddLooks.made("snail feeler%s" % skin.to_html(), func(s: Soft) -> void:
		s.limb(Vector3.ZERO, Vector3(0, 0.235, 0), 0.029, 0.020, skin, true, 9)
		s.ball(Vector3(0, 0.262, 0), Vector3(0.050, 0.052, 0.050), skin.lightened(0.2), Basis.IDENTITY, 9)
		s.ball(Vector3(0, 0.268, -0.028), Vector3(0.033, 0.037, 0.027), OddLooks.INK, Basis.IDENTITY, 8)
		s.ball(Vector3(0.011, 0.283, -0.050), Vector3.ONE * 0.0105, OddLooks.shine(), Basis.IDENTITY, 5))


static func _box(s: Soft, at: Vector3, size: Vector3, c: Color) -> void:
	DawnBoatModel.slab(s, at, size, c)


## In brown paper with a string round it, a little squashed. Stands on y 0.
static func parcel() -> ArrayMesh:
	return OddLooks.made("snail parcel", func(s: Soft) -> void:
		_box(s, Vector3(0, 0.125, 0), Vector3(0.36, 0.25, 0.30), PAPER)
		for i in 2:
			_box(s, Vector3(0, 0.125, 0), Vector3(0.026, 0.262, 0.312) if i == 0 else Vector3(0.372, 0.262, 0.026), STRING)
		s.bow(Vector3(0, 0.262, 0), 0.075, OddLooks.RED, Basis(Vector3.RIGHT, -PI * 0.42))
		# The stamp, and three lines of an address nobody could read.
		s.ball(Vector3(0.115, 0.185, -0.152), Vector3(0.036, 0.040, 0.004), OddLooks.TEAL, Basis.IDENTITY, 6)
		for i in 3:
			s.limb(Vector3(-0.13, 0.17 - 0.032 * i, -0.154), Vector3(-0.045 - 0.014 * (i % 2), 0.17 - 0.032 * i, -0.154), 0.005, 0.005, OddLooks.INK.lightened(0.2), true, 5))


## With the lid off, and small houses in wood wool.
static func opened() -> ArrayMesh:
	return OddLooks.made("snail parcel open", func(s: Soft) -> void:
		for side: float in [-1.0, 1.0]:
			_box(s, Vector3(0.168 * side, 0.115, 0), Vector3(0.028, 0.23, 0.30), PAPER)
			_box(s, Vector3(0, 0.115, 0.138 * side), Vector3(0.34, 0.23, 0.028), PAPER)
			_box(s, Vector3(0.235 * side, 0.215, 0), Vector3(0.14, 0.014, 0.28), PAPER.lightened(0.1))
		_box(s, Vector3(0, 0.03, 0), Vector3(0.33, 0.05, 0.27), PAPER.darkened(0.2))
		for i in 26:
			var a := i * 2.4
			var at := Vector3(sin(a) * 0.125 * sqrt(fposmod(i * 0.37, 1.0)), 0.13 + 0.016 * (i % 4), cos(a) * 0.10 * sqrt(fposmod(i * 0.61, 1.0)))
			s.arc(Transform3D(Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.7 * sin(i)), at), Vector2(0.035, 0.022), 0.0, 4.2, 0.005, OddLooks.CREAM.darkened(0.10 * (i % 2)), 6)
		_coil(s, Vector3(-0.075, 0.205, 0.0), 0.24, COILS[1])
		_coil(s, Vector3(0.075, 0.200, 0.03), 0.22, COILS[0]))


static func bow() -> ArrayMesh:
	return OddLooks.made("snail bow", func(s: Soft) -> void: s.bow(Vector3.ZERO, 0.11, OddLooks.MUSTARD, Basis(Vector3.UP, PI)))


static func heart() -> ArrayMesh:
	return OddLooks.made("snail heart", func(s: Soft) -> void: s.heart(Vector3.ZERO, 0.11, Color(OddLooks.RED.lightened(0.15), 0.7)))


## A snail's house that nobody lives in: a round door, a lit window and a chimney. For a table.
static func house(s: Soft) -> void:
	var k := 0.62
	_coil(s, Vector3(0, 0.172, 0.0), k, [Color("5aa7a0"), Color("fdf3dc")])
	TokenLooks.turn(s, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.135], [0.012, 0.142], [0.022, 0.130], [0.026, 0.0]], func(_i: int, _j: int) -> Color: return OddLooks.GREEN, 22)
	# The door looks along +Z, like everything on a table does.
	var on := Basis(Vector3.UP, PI * 0.5)
	s.ball(Vector3(0.122, 0.092, 0.035), Vector3(0.050, 0.066, 0.016), OddLooks.DARK, on, 9)
	s.ball(Vector3(0.130, 0.090, 0.035), Vector3(0.041, 0.056, 0.014), OddLooks.RED, on, 9)
	s.ball(Vector3(0.146, 0.088, 0.060), Vector3.ONE * 0.0065, OddLooks.BRASS, Basis.IDENTITY, 5)
	s.ball(Vector3(0.128, 0.215, 0.0), Vector3(0.034, 0.034, 0.012), OddLooks.DARK, on, 8)
	s.ball(Vector3(0.134, 0.215, 0.0), Vector3(0.027, 0.027, 0.012), MeshKit.glow(Color("ffd890"), 0.5), on, 8)
	s.limb(Vector3(0, 0.285, -0.03), Vector3(0, 0.345, -0.03), 0.022, 0.026, OddLooks.CREAM.darkened(0.12), true, 9)
	var low := INF
	for v in s.verts:
		low = minf(low, v.y)
	for i in s.verts.size():
		s.verts[i] = (s.verts[i] - Vector3(0, low, 0)) * 0.78
