class_name KiteLooks
## Six paper kites. Each is sewn flat on x and y with its nose up, about a metre and a half wide,
## with a painted front that looks to -Z, down to whoever flies it. Round edges, a face where it
## has one, and a tail of bows with a paper lantern at the end.

const NAMES := ["Manta", "Round fish", "Leaf", "Moth", "Moon", "Duck"]
## Paper, second colour, bows.
const COLOURS := [
	["Coral", Color("f0846a"), Color("fff1d8"), Color("5fb0a5")],
	["Sea", Color("4f9fb5"), Color("eaf6ee"), Color("ffc65c")],
	["Honey", Color("f5b942"), Color("fff4d6"), Color("e8745f")],
	["Fern", Color("7cb36a"), Color("f3f3cf"), Color("f2a0b4")],
	["Plum", Color("9a78c4"), Color("f6e9f8"), Color("ffd25e")],
	["Rose", Color("ee92ac"), Color("fff3ee"), Color("7fb8d6")],
]
const INK := Color("3b2c3c")
const TAIL := 3.1                          # metres
const BLUSH := Color("f79a94")

static var _kept := {}
static var _skin: ShaderMaterial


static func skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/play_kite.gdshader")
	return _skin


## The whole kite with its tail. Without a tail it's the one in your paw or in a window.
static func kite(shape: int, colour: int, tail := true) -> ArrayMesh:
	shape = posmod(shape, NAMES.size())
	colour = posmod(colour, COLOURS.size())
	var key := [shape, colour, tail]
	if _kept.has(key):
		return _kept[key]
	var s := Soft.new()
	var row: Array = COLOURS[colour]
	match shape:
		0: _manta(s, row[1], row[2])
		1: _fish(s, row[1], row[2])
		2: _leaf(s, row[1], row[2])
		3: _moth(s, row[1], row[2])
		4: _moon(s, row[1], row[2])
		5: _duck(s, row[1], row[2])
	var body := s.verts.size()
	var along: Array = []
	along.resize(body)
	along.fill(Vector2.ZERO)
	if tail:
		_tail(s, along, foot(shape), row[1], row[3], row[2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = s.verts
	arrays[Mesh.ARRAY_NORMAL] = s.norms
	arrays[Mesh.ARRAY_COLOR] = s.cols
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array(along)
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.custom_aabb = AABB(Vector3(-4, -5, -4), Vector3(8, 9, 8)) if tail else AABB()
	_kept[key] = mesh
	return mesh


## The same without a tail and turned round, its face to whoever holds it.
static func small(shape: int, colour: int) -> ArrayMesh:
	var key := "small%d:%d" % [shape, colour]
	if not _kept.has(key):
		var from := kite(shape, colour, false).surface_get_arrays(0)
		var s := Soft.new()
		var v: PackedVector3Array = from[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = from[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = from[Mesh.ARRAY_COLOR]
		for i in range(0, v.size(), 3):
			# Paper is seen from both sides.
			for order: Array in [[0, 1, 2, 1.0], [0, 2, 1, -1.0]]:
				for j in 3:
					var at: int = i + int(order[j])
					s.verts.append(v[at] * Vector3(-1, 1, -1))
					s.norms.append(n[at] * Vector3(-1, 1, -1) * float(order[3]))
					s.cols.append(c[at])
		_kept[key] = s.commit()
	return _kept[key]


## Where the tail is tied on.
static func foot(shape: int) -> Vector3:
	return Vector3(0, [-0.50, -0.50, -0.66, -0.52, -0.60, -0.50][shape], 0.0)


## Paper bends back a little to both sides, so the wind slides off it.
static func _bow(p: Vector2, front := 0.0) -> Vector3:
	return Vector3(p.x, p.y, 0.20 * p.x * p.x + 0.05 * p.y * p.y - front)


## A sheet of paper with this outline, sewn round a middle all of it can be seen from, with a
## plump edge. `both` are the colours of its middle and its rim.
static func _paper(s: Soft, outline: Array, middle: Vector2, c: Color, rim: Color, front := 0.0, thick := 0.017) -> void:
	var rows: Array = []
	for part: float in [0.0, 0.3, 0.6, 0.85, 1.0]:
		var line: Array[Vector3] = []
		for p: Vector2 in outline:
			line.append(_bow(middle.lerp(p, part), front))
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return c, _bow(middle, front) + Vector3(0, 0, 5), true, false)
	var ring: Array = []
	var radii: Array = []
	for i in outline.size() + 1:
		ring.append(_bow(outline[i % outline.size()], front))
		radii.append(thick)
	s.chain(ring, radii, func(_i: int) -> Color: return rim)


## A flat spot of paint, on the front and on the back.
static func _spot(s: Soft, at: Vector2, size: Vector2, c: Color, turn := 0.0, front := 0.012, both := true) -> void:
	for side: float in [1.0, -1.0]:
		if side < 0.0 and not both:
			continue
		var rows: Array = []
		for part: float in [0.0, 0.6, 1.0]:
			var line: Array[Vector3] = []
			for i in 14:
				var a := TAU * i / 14.0
				line.append(_bow(at + (Vector2(cos(a), sin(a)) * size * part).rotated(turn), front * side))
			rows.append(line)
		s.sheet(rows, func(_i: int, _j: int) -> Color: return c, _bow(at) + Vector3(0, 0, side), true, false)


static func _line(s: Soft, points: Array, thick: float, c: Color, front := 0.012) -> void:
	for side: float in [1.0, -1.0]:
		var way: Array = []
		var radii: Array = []
		for p: Vector2 in points:
			way.append(_bow(p, front * side))
			radii.append(thick)
		s.chain(way, radii, func(_i: int) -> Color: return c)


## Two round eyes with a shine, a small mouth and warm cheeks.
static func _face(s: Soft, at: Vector2, wide: float, big: float, sleepy := false, mouth := true) -> void:
	for side: float in [-1.0, 1.0]:
		var eye := at + Vector2(wide * side, 0)
		if sleepy:
			var lid: Array = []
			for i in 7:
				var a := PI + PI * i / 6.0
				lid.append(eye + Vector2(cos(a), sin(a) * 0.75) * big * 1.1)
			_line(s, lid, 0.013, INK, 0.020)
		else:
			_spot(s, eye, Vector2(big, big * 1.22), INK, 0.0, 0.020)
			_spot(s, eye + Vector2(big * 0.30, big * 0.45), Vector2(big, big) * 0.34, Color.WHITE, 0.0, 0.027)
		_spot(s, eye + Vector2(big * 0.75 * side, -big * 1.75), Vector2(big * 0.95, big * 0.60), BLUSH, 0.0, 0.018)
	if mouth:
		var smile: Array = []
		for i in 7:
			var a := PI + PI * i / 6.0
			smile.append(at + Vector2(0, -big * 1.05) + Vector2(cos(a), sin(a) * 0.8) * big * 0.72)
		_line(s, smile, 0.011, INK, 0.020)


## Two crossed sticks behind the paper.
static func _sticks(s: Soft, high: float, low: float, wide: float, at: float) -> void:
	s.limb(_bow(Vector2(0, high), -0.028), _bow(Vector2(0, low), -0.028), 0.013, 0.013, Color("c4986a"), true, 6)
	var way: Array = []
	var radii: Array = []
	for i in 9:
		way.append(_bow(Vector2(lerpf(-wide, wide, i / 8.0), at), -0.030))
		radii.append(0.012)
	s.chain(way, radii, func(_i: int) -> Color: return Color("c4986a"))


## A smooth way through some points, `steps` for each of them.
static func _round(points: Array, closed := true, steps := 4) -> Array:
	var out: Array = []
	var n := points.size()
	for i in (n if closed else n - 1):
		var a: Vector2 = points[posmod(i - 1, n) if closed else maxi(i - 1, 0)]
		var b: Vector2 = points[i]
		var c: Vector2 = points[(i + 1) % n]
		var d: Vector2 = points[(i + 2) % n if closed else mini(i + 2, n - 1)]
		for j in steps:
			out.append(b.cubic_interpolate(c, a, d, float(j) / steps))
	if not closed:
		out.append(points[-1])
	return out


## Half a shape, from the top down its right side; the left one is the same.
static func _twice(half: Array) -> Array:
	var out := half.duplicate()
	for i in range(half.size() - 1, -1, -1):
		if absf(half[i].x) > 0.001:
			out.append(Vector2(-half[i].x, half[i].y))
	return out


static func _manta(s: Soft, c: Color, light: Color) -> void:
	var wings := _round(_twice([Vector2(0, 0.36), Vector2(0.20, 0.34), Vector2(0.50, 0.30), Vector2(0.80, 0.10), Vector2(0.98, -0.18), Vector2(0.72, -0.14), Vector2(0.42, -0.28), Vector2(0.16, -0.46), Vector2(0, -0.50)]))
	_sticks(s, 0.36, -0.50, 0.86, 0.10)
	_paper(s, wings, Vector2(0, 0.02), c, c.darkened(0.14))
	# A pale belly, gills, and the two fins it scoops its supper with.
	_spot(s, Vector2(0, -0.10), Vector2(0.25, 0.30), light, 0.0, 0.008)
	for side: float in [-1.0, 1.0]:
		var fin := _round([Vector2(0.11 * side, 0.30), Vector2(0.10 * side, 0.46), Vector2(0.17 * side, 0.56), Vector2(0.25 * side, 0.48), Vector2(0.25 * side, 0.32)])
		_paper(s, fin, Vector2(0.17 * side, 0.42), c.darkened(0.06), c.darkened(0.2), 0.004, 0.013)
		for i in 3:
			_line(s, [Vector2((0.11 + 0.035 * i) * side, -0.15 - 0.055 * i), Vector2((0.17 + 0.030 * i) * side, -0.12 - 0.055 * i)], 0.008, c.darkened(0.18), 0.014)
		for i in 3:
			_spot(s, Vector2((0.52 + 0.13 * i) * side, 0.09 - 0.09 * i), Vector2(0.050, 0.050) * (1.0 - 0.16 * i), light, 0.0, 0.010)
	_face(s, Vector2(0, 0.15), 0.150, 0.046)


static func _fish(s: Soft, c: Color, light: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var fin := _round([Vector2(0.44 * side, 0.12), Vector2(0.68 * side, 0.26), Vector2(0.80 * side, 0.08), Vector2(0.72 * side, -0.14), Vector2(0.44 * side, -0.12)])
		_paper(s, fin, Vector2(0.58 * side, 0.04), light, c.darkened(0.12), -0.006, 0.014)
		for i in 3:
			_line(s, [Vector2(0.50 * side, 0.07 - 0.07 * i), Vector2(0.70 * side, 0.13 - 0.10 * i)], 0.008, c, 0.006)
	var top := _round([Vector2(-0.16, 0.44), Vector2(-0.10, 0.64), Vector2(0.02, 0.60), Vector2(0.12, 0.68), Vector2(0.18, 0.44)])
	_paper(s, top, Vector2(0.0, 0.50), light, c.darkened(0.12), -0.006, 0.014)
	var ball: Array = []
	for i in 30:
		var a := TAU * i / 30.0
		ball.append(Vector2(sin(a) * 0.53, cos(a) * 0.50))
	_sticks(s, 0.48, -0.50, 0.50, 0.0)
	_paper(s, ball, Vector2.ZERO, c, c.darkened(0.14))
	_spot(s, Vector2(0, -0.21), Vector2(0.37, 0.25), light, 0.0, 0.009)
	for i in 5:
		_spot(s, Vector2(-0.26 + 0.13 * i, 0.33 - 0.035 * absf(i - 2.0)), Vector2(0.040, 0.034), c.lightened(0.28), 0.0, 0.010)
	_face(s, Vector2(0, 0.10), 0.205, 0.072, false, false)
	# A round, astonished mouth.
	_spot(s, Vector2(0, -0.085), Vector2(0.058, 0.050), INK, 0.0, 0.020)
	_spot(s, Vector2(0, -0.100), Vector2(0.034, 0.022), BLUSH, 0.0, 0.027)


static func _leaf(s: Soft, c: Color, light: Color) -> void:
	var blade := _round(_twice([Vector2(0, 0.74), Vector2(0.15, 0.53), Vector2(0.38, 0.30), Vector2(0.55, 0.03), Vector2(0.49, -0.26), Vector2(0.24, -0.47), Vector2(0, -0.54)]))
	_paper(s, blade, Vector2(0, 0.0), c, c.darkened(0.16))
	_line(s, [Vector2(0, 0.64), Vector2(0, 0.2), Vector2(0, -0.2), Vector2(0, -0.66)], 0.017, light, 0.010)
	for i in 4:
		var y := 0.36 - 0.215 * i
		var far: float = [0.23, 0.38, 0.41, 0.27][i]
		for side: float in [-1.0, 1.0]:
			_line(s, [Vector2(0, y - 0.09), Vector2(far * 0.55 * side, y - 0.015), Vector2(far * side, y + 0.085)], 0.010, light, 0.010)
	_sticks(s, 0.66, -0.54, 0.50, -0.02)
	# A ladybird that came along.
	_spot(s, Vector2(0.235, 0.165), Vector2(0.078, 0.066), Color("e2553f"), 0.5, 0.026, false)
	_spot(s, Vector2(0.300, 0.200), Vector2(0.032, 0.036), INK, 0.5, 0.030, false)
	for dot: Vector2 in [Vector2(0.21, 0.185), Vector2(0.245, 0.135), Vector2(0.20, 0.140)]:
		_spot(s, dot, Vector2(0.013, 0.013), INK, 0.0, 0.034, false)


static func _moth(s: Soft, c: Color, light: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var low := _round([Vector2(0.05 * side, -0.04), Vector2(0.40 * side, -0.06), Vector2(0.58 * side, -0.24), Vector2(0.46 * side, -0.47), Vector2(0.24 * side, -0.50), Vector2(0.08 * side, -0.30)])
		_paper(s, low, Vector2(0.30 * side, -0.25), light.lerp(c, 0.30), c.darkened(0.16), -0.010, 0.014)
		_spot(s, Vector2(0.36 * side, -0.27), Vector2(0.105, 0.105), c, 0.0, 0.004)
		_spot(s, Vector2(0.36 * side, -0.27), Vector2(0.048, 0.048), light, 0.0, 0.010)
		var top := _round([Vector2(0.05 * side, 0.10), Vector2(0.24 * side, 0.36), Vector2(0.60 * side, 0.52), Vector2(0.86 * side, 0.42), Vector2(0.82 * side, 0.16), Vector2(0.54 * side, -0.05), Vector2(0.06 * side, -0.12)])
		_paper(s, top, Vector2(0.42 * side, 0.18), c, c.darkened(0.16), 0.0)
		_spot(s, Vector2(0.55 * side, 0.25), Vector2(0.150, 0.150), light, 0.0, 0.010)
		_spot(s, Vector2(0.55 * side, 0.25), Vector2(0.090, 0.090), INK.lerp(c, 0.25), 0.0, 0.016)
		_spot(s, Vector2(0.58 * side, 0.285), Vector2(0.030, 0.030), Color.WHITE, 0.0, 0.022)
		_line(s, _round([Vector2(0.05 * side, 0.36), Vector2(0.12 * side, 0.54), Vector2(0.26 * side, 0.62)], false), 0.012, c.darkened(0.3), 0.0)
		_spot(s, Vector2(0.275 * side, 0.625), Vector2(0.034, 0.034), light, 0.0, 0.010)
	# A body like a plum in a fur collar.
	var body: Array = []
	for i in 22:
		var a := TAU * i / 22.0
		body.append(Vector2(sin(a) * 0.125, cos(a) * 0.36 - 0.08))
	_paper(s, body, Vector2(0, -0.08), c.darkened(0.22), c.darkened(0.32), 0.018, 0.015)
	for i in 3:
		_line(s, [Vector2(-0.095 + 0.012 * i, -0.16 - 0.085 * i), Vector2(0.095 - 0.012 * i, -0.16 - 0.085 * i)], 0.013, light.lerp(c, 0.2), 0.032)
	for i in 7:
		_spot(s, Vector2(-0.12 + 0.04 * i, 0.055 - 0.02 * absf(i - 3.0)), Vector2(0.036, 0.050), light, 0.0, 0.032)
	var head: Array = []
	for i in 18:
		var a := TAU * i / 18.0
		head.append(Vector2(sin(a) * 0.145, cos(a) * 0.130 + 0.24))
	_paper(s, head, Vector2(0, 0.24), c.lightened(0.10), c.darkened(0.2), 0.020, 0.014)
	_face(s, Vector2(0, 0.255), 0.068, 0.030)


static func _moon(s: Soft, c: Color, light: Color) -> void:
	# A fat sickle lying a little on its back, asleep.
	var rows: Array = []
	var rim: Array = []
	var inner: Array = []
	const N := 26
	for i in N + 1:
		var a := lerpf(-2.62, 2.62, float(i) / N) + PI - 0.42           # open to the upper right
		var out := Vector2(sin(a), cos(a)) * 0.66
		var thick := 0.055 + 0.46 * pow(cos((float(i) / N - 0.5) * PI), 0.72)
		rim.append(out)
		inner.append(out * (1.0 - thick / 0.66))
	for part: float in [0.0, 0.33, 0.66, 1.0]:
		var line: Array[Vector3] = []
		for i in N + 1:
			line.append(_bow(rim[i].lerp(inner[i], part)))
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return c, Vector3(0, 0, 5), false, false)
	var edge := rim.duplicate()
	for i in range(N, -1, -1):
		edge.append(inner[i])
	edge.append(rim[0])
	var way: Array = []
	var radii: Array = []
	for p: Vector2 in edge:
		way.append(_bow(p))
		radii.append(0.018)
	s.chain(way, radii, func(_i: int) -> Color: return c.darkened(0.14))
	var stick: Array = []
	var thin: Array = []
	for i in 9:
		stick.append(_bow(Vector2(0.45, 0.50).lerp(Vector2(-0.36, -0.52), i / 8.0), -0.032))
		thin.append(0.012)
	s.chain(stick, thin, func(_i: int) -> Color: return Color("c4986a"))
	for spot: Array in [[Vector2(-0.44, 0.24), 0.052], [Vector2(-0.50, 0.04), 0.030], [Vector2(0.36, -0.46), 0.045], [Vector2(0.20, -0.57), 0.026]]:
		_spot(s, spot[0], Vector2.ONE * float(spot[1]), c.lerp(light, 0.45), 0.0, 0.010)
	_face(s, Vector2(-0.255, -0.215), 0.120, 0.052, true)
	# One star hangs in the bend, on a thread.
	s.limb(_bow(Vector2(0.09, 0.62)), _bow(Vector2(0.13, 0.24)), 0.006, 0.006, light, false, 5)
	var star: Array = []
	for i in 10:
		var a := TAU * i / 10.0
		star.append(Vector2(0.135, 0.115) + Vector2(sin(a), cos(a)) * (0.150 if i % 2 == 0 else 0.080))
	_paper(s, _round(star, true, 3), Vector2(0.135, 0.115), light, light.darkened(0.18), 0.004, 0.012)


static func _duck(s: Soft, c: Color, light: Color) -> void:
	for side: float in [-1.0, 1.0]:
		var wing := _round([Vector2(0.18 * side, 0.12), Vector2(0.46 * side, 0.34), Vector2(0.80 * side, 0.40), Vector2(0.90 * side, 0.22), Vector2(0.76 * side, 0.10), Vector2(0.72 * side, -0.02), Vector2(0.54 * side, -0.07), Vector2(0.48 * side, -0.18), Vector2(0.20 * side, -0.20)])
		_paper(s, wing, Vector2(0.44 * side, 0.08), c, c.darkened(0.15), -0.006)
		for i in 3:
			_line(s, [Vector2((0.40 + 0.13 * i) * side, 0.02 + 0.08 * i), Vector2((0.50 + 0.14 * i) * side, -0.03 + 0.08 * i)], 0.010, c.darkened(0.16), 0.006)
		# Feet that dangle.
		var toe := _round([Vector2(0.11 * side, -0.44), Vector2(0.04 * side, -0.60), Vector2(0.12 * side, -0.565), Vector2(0.18 * side, -0.62), Vector2(0.235 * side, -0.555), Vector2(0.17 * side, -0.44)])
		_paper(s, toe, Vector2(0.14 * side, -0.52), Color("f08a3c"), Color("d9722b"), -0.012, 0.012)
	_sticks(s, 0.62, -0.50, 0.80, 0.18)
	var body: Array = []
	for i in 26:
		var a := TAU * i / 26.0
		body.append(Vector2(sin(a) * (0.30 + 0.05 * -cos(a)), cos(a) * 0.36 - 0.14))
	_paper(s, body, Vector2(0, -0.14), c, c.darkened(0.15), 0.006)
	_spot(s, Vector2(0, -0.20), Vector2(0.215, 0.250), light, 0.0, 0.018)
	var head: Array = []
	for i in 24:
		var a := TAU * i / 24.0
		head.append(Vector2(sin(a) * 0.255, cos(a) * 0.225 + 0.355))
	_paper(s, head, Vector2(0, 0.355), c.lightened(0.06), c.darkened(0.15), 0.016)
	for i in 3:
		_line(s, _round([Vector2(0.0, 0.57), Vector2(-0.05 + 0.05 * i, 0.64), Vector2(-0.09 + 0.09 * i, 0.70 - 0.02 * absf(i - 1.0))], false, 3), 0.013, c.darkened(0.10), 0.006)
	_face(s, Vector2(0, 0.405), 0.120, 0.042, false, false)
	_spot(s, Vector2(0, 0.300), Vector2(0.115, 0.058), Color("f08a3c"), 0.0, 0.026)
	_line(s, [Vector2(-0.095, 0.300), Vector2(0, 0.288), Vector2(0.095, 0.300)], 0.008, Color("c9622a"), 0.034)


## A ribbon with a bow every bit, and a paper lantern last. Only how far down each point sits is
## written into the mesh; where that is, the shader knows.
static func _tail(s: Soft, along: Array, at: Vector3, c: Color, bows: Color, light: Color) -> void:
	var put := func(d: float, fill: Callable) -> void:
		var from := s.verts.size()
		fill.call()
		for i in range(from, s.verts.size()):
			# Along the ribbon itself every corner has its own place, a bow moves as one.
			along.append(Vector2(d, 1.0))
	const STEPS := 26
	for i in STEPS:
		var a := TAIL * i / STEPS
		var b := TAIL * (i + 1) / STEPS
		var corners := [Vector3(-0.016, 0, 0), Vector3(0.016, 0, 0), Vector3(0, 0, 0.016), Vector3(0, 0, -0.016)]
		for pair: Array in [[corners[0], corners[1]], [corners[2], corners[3]]]:
			var n := Vector3.BACK if pair[0].x != 0.0 else Vector3.RIGHT
			for corner: Array in [[pair[0], a], [pair[1], a], [pair[1], b], [pair[0], a], [pair[1], b], [pair[0], b]]:
				s.verts.append(at + corner[0])
				s.norms.append(n)
				s.cols.append(light if i % 4 < 2 else bows)
				along.append(Vector2(corner[1], 1.0))
	for i in 6:
		var d := 0.36 + 0.46 * i
		var tone: Color = [bows, c, light][i % 3]
		put.call(d, func() -> void: s.bow(at, 0.088 - 0.004 * i, tone, Basis(Vector3.UP, 0.5 * i)))
	put.call(TAIL + 0.09, func() -> void:
		s.ball(at, Vector3(0.088, 0.098, 0.088), Color(1.0, 0.80, 0.42, 0.0), Basis.IDENTITY, 9)
		for y: float in [0.082, -0.082]:
			s.ball(at + Vector3(0, y, 0), Vector3(0.050, 0.020, 0.050), c.darkened(0.25), Basis.IDENTITY, 7)
		for y: float in [-0.035, 0.0, 0.035]:
			s.ring(at + Vector3(0, y, 0), Vector2.ONE * (0.090 - absf(y) * 0.22), 0.0035, Color(0.96, 0.66, 0.32, 0.45)))


## The spool in the paw, with string on it.
static func spool() -> ArrayMesh:
	if not _kept.has("spool"):
		var s := Soft.new()
		s.limb(Vector3(-0.13, 0, 0), Vector3(0.13, 0, 0), 0.020, 0.020, Color("c4986a"))
		for side: float in [-1.0, 1.0]:
			s.ball(Vector3(0.062 * side, 0, 0), Vector3(0.014, 0.060, 0.060), Color("b9764f"), Basis.IDENTITY, 9)
			s.ball(Vector3(0.138 * side, 0, 0), Vector3(0.018, 0.026, 0.026), Color("ef8a72"), Basis.IDENTITY, 7)
		for i in 5:
			s.ring(Vector3(-0.036 + 0.018 * i, 0, 0), Vector2(0.044, 0.044), 0.0105, Color("fbf3df") if i % 2 else Color("f0e2bf"), Basis(Vector3.BACK, PI * 0.5))
		_kept["spool"] = s.commit()
	return _kept["spool"]


## Where a kite is tied up: two turns of string and a bow.
static func knot() -> ArrayMesh:
	if not _kept.has("knot"):
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(0.050, 0.045, 0.050), Color("fbf3df"), Basis.IDENTITY, 7)
		for side: float in [-1.0, 1.0]:
			s.bow(Vector3(0, 0.012, 0.046 * side), 0.070, Color("ef8a72"), Basis.IDENTITY if side < 0.0 else Basis(Vector3.UP, PI))
		_kept["knot"] = s.commit()
	return _kept["knot"]


## What falls from two kites that have found each other.
static func bit(heart: bool) -> ArrayMesh:
	var key := "bit%s" % heart
	if not _kept.has(key):
		var s := Soft.new()
		for turn: Basis in [Basis.IDENTITY, Basis(Vector3.UP, PI)]:
			if heart:
				s.heart(Vector3(0, 0, -0.004), 0.085, Color.WHITE, turn)
			else:
				s.star(Vector3(0, 0, -0.004), 0.10, Color.WHITE, turn)
		_kept[key] = s.commit()
	return _kept[key]
