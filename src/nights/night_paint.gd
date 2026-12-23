class_name NightPaint
## Paints the six cards: layers of soft coloured paper on a night sky. Everything is put down
## at a height of its own, so no two layers ever lie in the same plane.

var s: Soft
var z := 0.0145
const W := NightCards.ART_W
const H := NightCards.ART_H


func _init(into: Soft) -> void:
	s = into


## From -1 to 1 across and up the picture, to a place on the card.
func _at(p: Vector2, lift := 0.0) -> Vector3:
	return Vector3(p.x * W, NightCards.ART_Y + p.y * H, z + lift)


func _next(step := 0.0016) -> void:
	z += step


## Paper with a light behind it. Only a little, or it all goes white under a lamp.
static func _lit(c: Color, much := 0.45) -> Color:
	return MeshKit.glow(c, much * 0.30)


## The night behind it all, from the top colour to the low one, with round corners.
func _night(top: Color, low: Color) -> void:
	var line := NightCards._round(Vector2(W, H), 0.030, 6)
	var rows := 14
	for i in rows:
		var y0 := lerpf(-H, H, float(i) / rows)
		var y1 := lerpf(-H, H, float(i + 1) / rows)
		var c0 := low.lerp(top, float(i) / rows)
		var c1 := low.lerp(top, float(i + 1) / rows)
		var x0 := _edge(line, y0)
		var x1 := _edge(line, y1)
		var a := Vector3(-x0, NightCards.ART_Y + y0, z)
		var b := Vector3(x0, NightCards.ART_Y + y0, z)
		var c := Vector3(x1, NightCards.ART_Y + y1, z)
		var d := Vector3(-x1, NightCards.ART_Y + y1, z)
		NightCards._tri(s, a, b, c, Vector3.BACK, c0, c0, c1)
		NightCards._tri(s, a, c, d, Vector3.BACK, c0, c1, c1)
	_next()


static func _edge(line: PackedVector2Array, y: float) -> float:
	var r := 0.030
	var over := absf(y) - (H - r)
	return W if over <= 0.0 else W - r + sqrt(maxf(0.0, r * r - over * over))


## A round flat button of paper, a little raised in the middle.
func _dot(p: Vector2, r: float, c: Color, tall := 1.0, lift := 0.0, fine := 5) -> void:
	var at := _at(p, lift)
	var high := minf(r * 0.45, 0.0065)
	var sides := fine * 2
	for i in sides:
		var a := Vector2.from_angle(TAU * i / sides) * Vector2(1, tall)
		var b := Vector2.from_angle(TAU * (i + 1) / sides) * Vector2(1, tall)
		var q := [Vector3(a.x * r, a.y * r, 0), Vector3(b.x * r, b.y * r, 0), Vector3(b.x * r * 0.68, b.y * r * 0.68, high * 0.74), Vector3(a.x * r * 0.68, a.y * r * 0.68, high * 0.74), Vector3(0, 0, high)]
		var n := [Vector3(a.x, a.y, 0.35).normalized(), Vector3(b.x, b.y, 0.35).normalized(), Vector3(b.x * 0.6, b.y * 0.6, 0.8).normalized(), Vector3(a.x * 0.6, a.y * 0.6, 0.8).normalized(), Vector3.BACK]
		for t: int in [0, 2, 1, 0, 3, 2, 3, 4, 2]:
			s.verts.append(at + q[t])
			s.norms.append(n[t])
			s.cols.append(c)


## A soft line through these points: a strip with a round back.
func _line(points: PackedVector2Array, r0: float, r1: float, c: Color, lift := 0.0) -> void:
	var last := points.size() - 1
	var rows: Array = []
	var ways: Array[Vector3] = []
	for i in points.size() + 2:
		# One more at each end, narrow, so it doesn't end in a cut.
		var n := clampi(i - 1, 0, last)
		var at := _at(points[n], lift)
		var way := (_at(points[mini(n + 1, last)]) - _at(points[maxi(n - 1, 0)])).normalized()
		var side := Vector3(-way.y, way.x, 0)
		var r := lerpf(r0, r1, float(n) / maxi(last, 1))
		if i == 0 or i == last + 2:
			at += way * r * (-0.75 if i == 0 else 0.75)
			r *= 0.45
		var row: Array[Vector3] = []
		for j in 5:
			var a := PI * j / 4.0
			row.append(at + side * cos(a) * r + Vector3.BACK * sin(a) * r * 0.9)
		rows.append(row)
		ways.append(side)
	for i in rows.size() - 1:
		for j in 4:
			var q := [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
			var n := []
			for t: Array in [[i, j], [i, j + 1], [i + 1, j + 1], [i + 1, j]]:
				var a: float = PI * t[1] / 4.0
				n.append((ways[t[0]] * cos(a) + Vector3.BACK * sin(a)).normalized())
			var order := [0, 1, 2, 0, 2, 3]
			if (q[2] - q[0]).cross(q[1] - q[0]).z < 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for t: int in order:
				s.verts.append(q[t])
				s.norms.append(n[t])
				s.cols.append(c)


func _ring(p: Vector2, r: float, thick: float, c: Color, tall := 0.62) -> void:
	var line := PackedVector2Array()
	for i in 19:
		var a := TAU * i / 18.0
		line.append(p + Vector2(cos(a) * r / W, sin(a) * r * tall / H))
	_line(line, thick, thick, c)


## A hill of sand along the lower edge.
func _sand(high: Array, c: Color) -> void:
	var n := 24
	for i in n:
		var x0 := lerpf(-0.965, 0.965, float(i) / n)
		var x1 := lerpf(-0.965, 0.965, float(i + 1) / n)
		var y0 := _hill(high, x0)
		var y1 := _hill(high, x1)
		var a := _at(Vector2(x0, _low(x0)))
		var b := _at(Vector2(x1, _low(x1)))
		NightCards._tri(s, a, b, _at(Vector2(x1, y1)), Vector3.BACK, c.darkened(0.12), c.darkened(0.12), c)
		NightCards._tri(s, a, _at(Vector2(x1, y1)), _at(Vector2(x0, y0)), Vector3.BACK, c.darkened(0.12), c, c)
	_next()


## The lower edge of the picture there: its corners are round.
static func _low(x: float) -> float:
	var over := absf(x) * W - (W - 0.030)
	return -0.985 + (0.0 if over <= 0.0 else (0.030 - sqrt(maxf(0.0, 0.0009 - over * over))) / H)


static func _hill(high: Array, x: float) -> float:
	return float(high[0]) + float(high[1]) * sin(x * 2.3 + float(high[2])) + 0.03 * sin(x * 6.0 + float(high[2]) * 2.0)


static func _rng(from: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = from
	return rng


func _eyes(p: Vector2, r: float, apart: float) -> void:
	for x: float in [-1.0, 1.0]:
		_dot(p + Vector2(x * apart, 0), r, NightLooks.INK, 1.15, 0.006)
		_dot(p + Vector2(x * apart + r * 0.35 / W, r * 0.45 / H), r * 0.36, _lit(Color.WHITE, 0.5), 1.0, 0.0085, 4)


# ------------------------------------------------------------------ the six

func snow() -> void:
	_night(Color("2c6f8f"), Color("123a5c"))
	# The waves, seen from below.
	for i in 3:
		var line := PackedVector2Array()
		for j in 17:
			var x := lerpf(-0.93, 0.93, j / 16.0)
			line.append(Vector2(x, 0.86 - i * 0.075 + 0.030 * sin(x * 7.0 + i * 1.7)))
		_line(line, 0.0034, 0.0034, [Color("9adbe0"), Color("5fb0c4"), Color("418da8")][i])
	_next()
	_sand([-0.70, 0.06, 0.4], Color("6f86a0"))
	for c: Array in [[Vector2(-0.52, -0.60), 0.060, "c98bb0"], [Vector2(0.60, -0.58), 0.068, "f0ad8e"], [Vector2(0.06, -0.52), 0.094, "e58c98"], [Vector2(-0.24, -0.76), 0.050, "f0ad8e"], [Vector2(0.36, -0.78), 0.046, "c98bb0"]]:
		var tone := Color(c[2])
		var r: float = c[1]
		_dot(c[0], r, tone, 0.80, 0.0, 9)
		for i in 9:
			var a := PI * (0.10 + 0.80 * fposmod(i * 0.618, 1.0))
			var far := r * (0.30 + 0.58 * float(i % 3) / 2.0)
			_dot(c[0] + Vector2(cos(a) * far / W, sin(a) * far * 0.80 / H), 0.0088, _lit(NightLooks.CREAM.lerp(tone, 0.2), 0.5), 1.0, 0.0055, 4)
		_next(0.0009)
	_next()
	var rng := _rng(12)
	for i in 96:
		var up := pow(rng.randf(), 0.85)
		var wide := 0.16 + 0.62 * up
		var p := Vector2(rng.randfn(0.04, wide * 0.52), lerpf(-0.36, 0.80, up))
		if absf(p.x) > 0.92:
			continue
		var tone: Color = [Color("ff8f9a"), Color("ffc46a"), Color("fff0d8"), Color("ff8f9a"), Color("ffd27f")][i % 5]
		_dot(p, rng.randf_range(0.0036, 0.0082) * (1.25 if i % 11 == 0 else 1.0), _lit(tone, 0.7), 1.0, 0.0, 4)


func choir() -> void:
	_night(Color("35507f"), Color("1a2c55"))
	for r: Array in [[Vector2(-0.56, 0.42), 0.036, "8fe6c4"], [Vector2(-0.50, 0.70), 0.052, "8fe6c4"], [Vector2(-0.02, 0.50), 0.044, "ffcf7a"], [Vector2(0.05, 0.80), 0.060, "ffcf7a"], [Vector2(0.52, 0.36), 0.032, "cfa8ff"], [Vector2(0.57, 0.62), 0.050, "cfa8ff"], [Vector2(0.84, 0.70), 0.026, "9cc8ff"], [Vector2(-0.86, 0.66), 0.026, "9cc8ff"]]:
		_ring(r[0], r[1], 0.0040, _lit(Color(r[2]), 0.7))
	_next(0.003)
	for e: Array in [[-0.80, 0.02, "a8bfe6", 0.75], [0.82, 0.05, "a8bfe6", 0.75], [-0.42, 0.13, "a9d8c4", 0.95], [0.44, 0.08, "cdb0e2", 0.95], [0.02, 0.20, "f2b99a", 1.18]]:
		var tone := Color(e[2])
		var big: float = e[3]
		var line := PackedVector2Array()
		var lean := 0.07 if e[0] < 0.0 else -0.05
		for i in 9:
			var t := i / 8.0
			line.append(Vector2(e[0] + lean * sin(t * 2.6) * 1.3, lerpf(-0.86, e[1], t)))
		_line(line, 0.0135 * big, 0.0165 * big, tone)
		for i in 4:
			_dot(line[2 + i], 0.0052 * big, _lit(NightLooks.CREAM, 0.6), 1.2, 0.0145 * big, 4)
		var head := line[8] + Vector2(0, 0.075 * big)
		s.ball(_at(head), Vector3(0.0265 * big, 0.027 * big, 0.018 * big), tone, Basis.IDENTITY, 7)
		var face := 0.0155 * big
		for x: float in [-1.0, 1.0]:
			_dot(head + Vector2(x * 0.040 * big, 0.030 * big), 0.0068 * big, NightLooks.INK, 1.2, face)
			_dot(head + Vector2(x * 0.040 * big + 0.007, 0.055 * big), 0.0024 * big, _lit(Color.WHITE), 1.0, face + 0.003, 4)
			_dot(head + Vector2(x * 0.070 * big, -0.040 * big), 0.0042 * big, NightLooks.BLUSH, 0.7, face - 0.002, 4)
		_dot(head + Vector2(0, -0.062 * big), 0.0062 * big, Color("7c3f4c"), 1.25, face + 0.001)
	_next(0.016)
	_sand([-0.70, 0.05, 1.0], Color("7f8fae"))
	for i in 9:
		_dot(Vector2(-0.86 + i * 0.215, -0.84 + 0.03 * float(i % 2)), 0.0115, NightLooks.PALE.darkened(0.15), 0.7)


func tree() -> void:
	_night(Color("3a3a78"), Color("1a2148"))
	var rng := _rng(5)
	for i in 26:
		_dot(Vector2(rng.randf_range(-0.94, 0.94), rng.randf_range(-0.3, 0.92)), rng.randf_range(0.0016, 0.0032), _lit(Color("ffdca0"), 0.6), 1.0, 0.0, 4)
	_next()
	_sand([-0.74, 0.04, 2.2], Color("67759c"))
	_line(PackedVector2Array([Vector2(0, -0.80), Vector2(0.0, 0.74)]), 0.013, 0.005, Color("3f7f74"))
	_next(0.004)
	# The stair, from the front: each turn hangs like a garland.
	var tones := [Color("ffb84f"), Color("ff8d8d"), Color("ffe2a0"), Color("8fe0c8"), Color("c9a5ff")]
	var n := 0
	for i in 7:
		var u := i / 6.6
		var wide := lerpf(0.62, 0.07, pow(u, 0.88))
		var y := lerpf(-0.60, 0.68, u)
		var line := PackedVector2Array()
		for j in 13:
			var t := lerpf(-1.0, 1.0, j / 12.0)
			line.append(Vector2(t * wide * W / H * 0.62, y + 0.055 * t - 0.075 * (1.0 - t * t) * lerpf(1.0, 0.35, u)))
		_line(line, 0.0088, 0.0072, Color("4f9a86").lightened(0.05 * (i % 2)))
		_line(line, 0.0030, 0.0030, Color("a5d6a8"), 0.008)
		var many := maxi(1, 6 - i)
		for j in many:
			var spot := line[clampi(roundi((j + 0.5) / many * 12.0), 0, 12)]
			var tone: Color = tones[n % 5]
			if (n + i) % 3 == 0:
				_house(spot + Vector2(0, 0.075), 0.0155, tone)
			else:
				_dot(spot + Vector2(0, -0.055), 0.0075, _lit(tone, 0.75), 1.0, 0.009)
			n += 1
		_next(0.0012)
	_house(Vector2(0.0, 0.83), 0.0185, Color("ffc865"))
	for x: float in [-0.80, -0.62, 0.70, 0.86]:
		_house(Vector2(x, -0.72 + 0.06 * absf(x)), 0.0165, tones[int(absf(x) * 10.0) % 5])


## A tiny snail with its lamp lit.
func _house(p: Vector2, r: float, tone: Color) -> void:
	_dot(p + Vector2(-0.35 * r / W, -0.80 * r / H), r * 1.05, Color("f2d9b8"), 0.34, 0.009)
	_dot(p, r, tone.lerp(Color("e8937a"), 0.35), 1.0, 0.010, 6)
	_dot(p, r * 0.52, _lit(Color("ffdf90"), 0.85), 1.0, 0.010 + minf(r * 0.45, 0.0065) * 0.8, 5)


func burst() -> void:
	_night(Color("35275f"), Color("171c44"))
	_sand([-0.76, 0.05, 0.2], Color("5c5f92"))
	for f: Array in [[-0.74, "ff9f7f"], [-0.44, "9f8fe8"], [-0.10, "5fc4c0"], [0.22, "ff9f7f"], [0.52, "9f8fe8"], [0.80, "5fc4c0"]]:
		var p := Vector2(f[0], -0.74 + 0.05 * sin(float(f[0]) * 9.0))
		for i in 7:
			var a := PI * (i + 0.5) / 7.0
			_line(PackedVector2Array([p, p + Vector2(cos(a) * 0.020 / W, sin(a) * 0.017 / H)]), 0.0044, 0.0058, Color(f[1]).lightened(0.12))
		_dot(p, 0.0075, _lit(Color("ffe3b8"), 0.6), 0.8, 0.005)
	_next(0.002)
	for b: Array in [[Vector2(-0.50, 0.30), 0.098, "ff8fa8", "ffd9a0", 14], [Vector2(0.52, 0.22), 0.084, "8fe8d2", "e8fff0", 12], [Vector2(0.06, 0.52), 0.074, "ffcb66", "fff2c8", 12], [Vector2(-0.06, -0.12), 0.048, "bb98ff", "f0dcff", 9], [Vector2(0.86, 0.72), 0.036, "ff8fa8", "ffd9a0", 8]]:
		var middle: Vector2 = b[0]
		var far: float = b[1]
		var many: int = b[4]
		for i in many:
			var a := TAU * i / many + far * 30.0
			var line := PackedVector2Array()
			for j in 5:
				var t := lerpf(0.26, 1.0, j / 4.0)
				line.append(middle + Vector2(cos(a) * far * t / W, (sin(a) * far * t - 0.016 * t * t * far / 0.09) / H))
			_line(line, 0.0018, 0.0036, _lit(Color(b[2]), 0.6))
			_dot(line[4], 0.0066, _lit(Color(b[3]), 0.8), 1.0, 0.002)
			var mid := a + PI / many
			_dot(middle + Vector2(cos(mid) * far * 0.72 / W, (sin(mid) * far * 0.72 - 0.008) / H), 0.0042, _lit(Color(b[2]), 0.7), 1.0, 0.0, 4)
		# In its middle sits the star that did it.
		_dot(middle, 0.0155 * clampf(far / 0.085, 0.55, 1.0), Color(b[2]).lightened(0.45), 1.0, 0.004, 6)
		if far > 0.06:
			_eyes(middle + Vector2(0, 0.012), 0.0030, 0.021)
		_next(0.0012)


func school() -> void:
	_night(Color("1f4a78"), Color("131f4a"))
	# The line they draw.
	var line := PackedVector2Array()
	for i in 73:
		var a := TAU * i / 72.0
		var wide := 0.62 + 0.26 * cos(a * 5.0)
		line.append(Vector2(cos(a) * wide * 0.96, 0.10 + sin(a) * wide * 0.86))
	for i in line.size() - 1:
		var t := float(i) / 72.0
		var hue := Color("48e0dc").lerp(Color("ff7fd0"), 0.5 - 0.5 * cos(t * TAU))
		_line(PackedVector2Array([line[i], line[i + 1]]), 0.0036, 0.0036, _lit(hue, 0.75))
	_next(0.003)
	for q: Array in [[Vector2(0.0, 0.16), 0.074, "ffd9a0", 0.0, "ffb84f"], [Vector2(-0.70, -0.44), 0.054, "f3d3dc", 0.22, "48e0dc"], [Vector2(0.70, -0.40), 0.054, "f3d3dc", -0.22, "ff8fd8"], [Vector2(-0.80, 0.58), 0.036, "f3d3dc", 0.35, "ff8fd8"], [Vector2(0.80, 0.60), 0.036, "f3d3dc", -0.35, "48e0dc"]]:
		_squid(q[0], q[1], Color(q[2]), q[3], Color(q[4]))
		_next(0.002)


func _squid(p: Vector2, tall: float, skin: Color, lean: float, ink: Color) -> void:
	var turn := func(q: Vector2, lift: float) -> Vector3:
		var r := q.rotated(lean) * tall
		return _at(p, lift) + Vector3(r.x, r.y, 0)
	for i in 5:
		var x := (i - 2) * 0.115
		NightLooks._tube(s, [turn.call(Vector2(x, -0.36), 0.002), turn.call(Vector2(x * 1.25, -0.54), 0.002), turn.call(Vector2(x * 1.5, -0.72 - 0.07 * float(i % 2)), 0.002)], [tall * 0.070, tall * 0.058, tall * 0.045], func(_j: int) -> Color: return skin.darkened(0.08), 6)
	for x: float in [-1.0, 1.0]:
		s.ball(turn.call(Vector2(x * 0.30, 0.42), 0.002), Vector3(tall * 0.20, tall * 0.15, 0.004), skin.darkened(0.06), Basis(Vector3.BACK, lean + x * 0.5), 5)
	var turned := Basis(Vector3.BACK, lean)
	s.drop(turn.call(Vector2(0, -0.44), 0.004), turn.call(Vector2(0, 0.86), 0.004), tall * 0.34, 0.010, skin, false, Vector3.BACK)
	for i in 3:
		var y := 0.18 + i * 0.17
		s.ball(turn.call(Vector2(0, y), 0.0125 - 0.0014 * i), Vector3(tall * (0.23 - 0.055 * i), tall * 0.036, 0.0028), _lit(ink, 0.8), turned, 5)
	for x: float in [-1.0, 1.0]:
		s.ball(turn.call(Vector2(x * 0.155, -0.12), 0.012), Vector3(tall * 0.105, tall * 0.125, 0.005), NightLooks.WHITE, turned, 5)
		s.ball(turn.call(Vector2(x * 0.140, -0.125), 0.0155), Vector3(tall * 0.066, tall * 0.086, 0.004), NightLooks.INK, turned, 5)
		s.ball(turn.call(Vector2(x * 0.140 + 0.022, -0.085), 0.0188), Vector3(tall * 0.024, tall * 0.027, 0.002), _lit(Color.WHITE, 0.5), turned, 4)


func sky() -> void:
	_night(Color("1c2750"), Color("0b1230"))
	var rng := _rng(77)
	for i in 74:
		_dot(Vector2(rng.randf_range(-0.94, 0.94), rng.randf_range(-0.42, 0.93)), rng.randf_range(0.0014, 0.0036), _lit([Color("bcd4ff"), Color("ffe6b4"), Color("ffffff")][i % 3], 0.6), 1.0, 0.0, 4)
	_next()
	var boat: Array = NightLooks.drawings()[0]
	for stroke: PackedVector2Array in boat:
		var line := PackedVector2Array()
		for q in stroke:
			line.append(Vector2(q.x * 0.60, 0.20 + q.y * 0.70))
		_line(line, 0.0015, 0.0015, Color("6f7fae"))
	_next(0.0014)
	for q in NightLooks.along(boat, 62):
		_dot(Vector2(q.x * 0.60, 0.20 + q.y * 0.70), 0.0056, _lit(Color("ffe2a0"), 0.85), 1.0, 0.0, 5)
	_next()
	_sand([-0.74, 0.05, 0.9], Color("3d4a78"))
	# The ones that stayed in bed.
	for i in 13:
		var p := Vector2(-0.66 + i * 0.108, -0.75 + 0.06 * sin(i * 1.9))
		_dot(p, 0.0125, _lit(Color("dfe8ff").lerp(Color("ffe6b4"), float(i % 3) * 0.5), 0.35), 1.0, 0.0, 6)
		for x: float in [-1.0, 1.0]:
			_line(PackedVector2Array([p + Vector2(x * 0.017 - 0.007, 0.004), p + Vector2(x * 0.017, -0.006), p + Vector2(x * 0.017 + 0.007, 0.004)]), 0.0010, 0.0010, NightLooks.INK, 0.0062)
