class_name PartyLooks
## Garlands, cups, the big boat and everything else that comes out for a party.

const COLS := [Color("e78873"), Color("f3c765"), Color("7dbdb2"), Color("b79ad6"), Color("fff0cf")]
const SEATS: Array[Vector3] = [Vector3(-0.50, 0.44, -1.62), Vector3(0.50, 0.44, -1.62), Vector3(-0.52, 0.44, -0.54), Vector3(0.52, 0.44, -0.54),
	Vector3(-0.52, 0.44, 0.54), Vector3(0.52, 0.44, 0.54), Vector3(-0.50, 0.44, 1.62), Vector3(0.50, 0.44, 1.62)]


static func made(key: String, fill: Callable) -> ArrayMesh:
	return TokenLooks.made("party_" + key, fill)


# ------------------------------------------------------------------ garlands

## How far a string hangs down in its middle.
static func sag(long: float) -> float:
	return clampf(long * 0.10, 0.06, 0.42)


static func along(long: float, t: float) -> Vector3:
	return Vector3(long * t, -sag(long) * 4.0 * t * (1.0 - t), 0)


## A string with paper flags, from the start of our X to `long` metres on. `big` is the size of a flag.
static func garland(long: float, big := 1.0) -> ArrayMesh:
	var key := "garland%d_%d" % [roundi(long * 10.0), roundi(big * 10.0)]
	return made(key, func(s: Soft) -> void:
		var bits := maxi(6, ceili(long / (0.22 * big)))
		for i in bits:
			s.limb(along(long, i / float(bits)), along(long, (i + 1) / float(bits)), 0.0085 * big, 0.0085 * big, Color("f6e7c8"), false, 6)
		for x: float in [0.0, long]:
			s.ball(Vector3(x, 0, 0), Vector3.ONE * 0.026 * big, TokenLooks.BRASS, Basis.IDENTITY, 7)
		for i in range(1, bits):
			var at := along(long, i / float(bits))
			var c: Color = COLS[i % COLS.size()]
			if i % 4 == 0:
				# A small paper lamp among the flags.
				s.limb(at, at - Vector3.UP * 0.045 * big, 0.005 * big, 0.005 * big, TokenLooks.DARK, false, 5)
				s.ball(at - Vector3.UP * 0.105 * big, Vector3(0.062, 0.066, 0.062) * big, MeshKit.glow(Color("ffd58a"), 0.42), Basis.IDENTITY, 9)
				s.ball(at - Vector3.UP * 0.045 * big, Vector3(0.024, 0.010, 0.024) * big, TokenLooks.DARK, Basis.IDENTITY, 6)
			else:
				_flag(s, at, c, big, i % 2 == 0))


## Round at the bottom or with two round tips, thick enough to have an edge.
static func _flag(s: Soft, at: Vector3, c: Color, big: float, tips: bool) -> void:
	var rows: Array = []
	for i in 8:
		var y := i / 7.0
		var line: Array[Vector3] = []
		for j in 7:
			var x := (j - 3) / 3.0
			var wide := 0.076 * (1.0 - 0.10 * y) if tips else 0.078 * sqrt(maxf(0.02, 1.0 - y * y * 0.92))
			var down := 0.165 * y - (0.050 * (1.0 - absf(x)) * smoothstep(0.55, 1.0, y) if tips else 0.0)
			line.append(at + Vector3(x * wide * big, -down * big + 0.004, 0.012 * big * sin(x * 1.5 + y * 2.2)))
		rows.append(line)
	s.sheet(rows, func(i: int, _j: int) -> Color: return c.lightened(0.10) if i in [4, 5] else c, at + Vector3(0, -0.1, -3.0), false, true)


## Small flags round the edge of a table, a little under its top. Round tables have `half.y` 0.
static func skirt(half: Vector2) -> ArrayMesh:
	return made("skirt%d_%d" % [roundi(half.x * 100.0), roundi(half.y * 100.0)], func(s: Soft) -> void:
		var line := PackedVector2Array()
		if half.y <= 0.0:
			for i in 40:
				line.append(Vector2.from_angle(TAU * i / 40.0) * half.x)
		else:
			line = NightCards._round(half, 0.10, 4)
		# Even steps along it, whatever its corners are.
		var long := 0.0
		for i in line.size():
			long += line[i].distance_to(line[(i + 1) % line.size()])
		var n := roundi(long / 0.150)
		var at := 0
		var gone := 0.0
		var spots: Array = []
		for k in n:
			var want := long * k / n
			while gone + line[at].distance_to(line[(at + 1) % line.size()]) < want:
				gone += line[at].distance_to(line[(at + 1) % line.size()])
				at += 1
			var a := line[at]
			var b := line[(at + 1) % line.size()]
			spots.append([a.lerp(b, (want - gone) / maxf(a.distance_to(b), 0.0001)), (b - a).normalized()])
		for k in n:
			var p: Vector2 = spots[k][0]
			var q: Vector2 = spots[(k + 1) % n][0]
			var mid := (p + q) * 0.5
			s.limb(Vector3(p.x, 0, p.y), Vector3(mid.x, -0.014, mid.y), 0.0065, 0.0065, Color("f6e7c8"), false, 5)
			s.limb(Vector3(mid.x, -0.014, mid.y), Vector3(q.x, 0, q.y), 0.0065, 0.0065, Color("f6e7c8"), false, 5)
			var one := Soft.new()
			_flag(one, Vector3.ZERO, COLS[k % COLS.size()], 0.60, k % 2 == 0)
			var way := (q - p).normalized()
			var place := Transform3D(Basis(Vector3(way.x, 0, way.y), Vector3.UP, Vector3(-way.y, 0, way.x)), Vector3(mid.x, -0.012, mid.y))
			s.verts.append_array(place * one.verts)
			s.norms.append_array(Transform3D(place.basis, Vector3.ZERO) * one.norms)
			s.cols.append_array(one.cols))


## A pole to tie a string to where there's no wall. Its top is at `high`.
static func pole(high: float) -> ArrayMesh:
	return made("pole%d" % roundi(high * 10.0), func(s: Soft) -> void:
		TokenLooks.turn(s, Vector3.ZERO, [[0.0, 0.0001], [0.0, 0.17], [0.05, 0.18], [0.10, 0.13], [0.12, 0.05], [0.12, 0.0001]], func(_i: int, _j: int) -> Color: return TokenLooks.DARK, 20)
		s.limb(Vector3(0, 0.08, 0), Vector3(0, high, 0), 0.036, 0.028, TokenLooks.HONEY, true, 12)
		for i in 5:
			var y := 0.35 + i * (high - 0.6) / 4.0
			s.ring(Vector3(0, y, 0), Vector2(0.034, 0.034), 0.010, COLS[i % COLS.size()], Basis(Vector3.RIGHT, 0.24), 1.3)
		s.ball(Vector3(0, high + 0.05, 0), Vector3(0.062, 0.062, 0.062), COLS[1], Basis.IDENTITY, 9))


## What a string looks like round somebody's ears.
static func tangle() -> ArrayMesh:
	return made("tangle", func(s: Soft) -> void:
		s.ring(Vector3.ZERO, Vector2(0.46, 0.45), 0.0095, Color("f6e7c8"), Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, 0.10), 1.0)
		for i in 9:
			var a := TAU * i / 9.0 + 0.3
			var tilt := Basis(Vector3.BACK, 0.16) * Basis(Vector3.RIGHT, 0.10)
			var one := Soft.new()
			_flag(one, Vector3.ZERO, COLS[i % COLS.size()], 0.86, i % 2 == 0)
			var place := Transform3D(tilt * Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.12), tilt * Vector3(cos(a) * 0.46, 0, sin(a) * 0.45))
			s.verts.append_array(place * one.verts)
			s.norms.append_array(Transform3D(place.basis, Vector3.ZERO) * one.norms)
			s.cols.append_array(one.cols))


# ------------------------------------------------------------------ on the table and in paws

static func cup(n: int) -> ArrayMesh:
	return made("cup%d" % (n % COLS.size()), func(s: Soft) -> void:
		var c: Color = COLS[n % COLS.size()]
		TokenLooks.turn(s, Vector3.ZERO, [[0.0, 0.0001], [0.0, 0.040], [0.008, 0.049], [0.050, 0.055], [0.094, 0.053], [0.098, 0.049], [0.094, 0.045], [0.078, 0.046], [0.076, 0.0001]],
			func(i: int, _j: int) -> Color: return Color("c9813f") if i == 7 else (c.lightened(0.22) if i in [3, 4, 5] else c), 22)
		s.ring(Vector3(0.062, 0.050, 0), Vector2(0.027, 0.027), 0.0085, c, Basis(Vector3.RIGHT, PI * 0.5), 1.0)
		for i in 3:
			var a := i * 2.1
			s.ball(Vector3(cos(a) * 0.022, 0.078, sin(a) * 0.022), Vector3(0.010, 0.004, 0.010), Color("f2d9a6"), Basis.IDENTITY, 5))


## A piece of what they're having, without its plate: a slice of the cake, or what's in the dish.
static func piece(dish: String) -> ArrayMesh:
	var food := CafeLooks.food(CafeMenu.sample(dish)) if CafeMenu.exists(dish) and not CafeLooks.soup(CafeMenu.sample(dish)) else null
	if food != null:
		return food
	var bake := dish.trim_prefix("bake:")
	if not dish.begins_with("bake:") or not Baking.BAKES.has(bake):
		bake = "honey_cake"
	return made("piece_" + bake, func(s: Soft) -> void:
		var k := MeshKit.new()
		var tone := BakeLooks._tones(bake, 3)
		match String(Baking.BAKES[bake].tin):
			"tray": BakeLooks._piece(k, Vector3.ZERO, bake, tone, false)
			"loaf": BakeLooks._loaf_slice(k, Vector3.ZERO, bake, tone)
			_: BakeLooks._round(k, Vector3.ZERO, bake, tone, 1, false, true)
		s.verts.append_array(k.verts)
		s.norms.append_array(k.norms)
		s.cols.append_array(k.cols))


## One candle, for whoever has the birthday.
static func candle(s: Soft) -> void:
	s.limb(Vector3(0, 0.0, 0), Vector3(0, 0.085, 0), 0.0085, 0.0085, Color("fff2d6"), true, 8)
	for i in 3:
		s.ring(Vector3(0, 0.016 + i * 0.024, 0), Vector2(0.0085, 0.0085), 0.0030, COLS[0], Basis(Vector3.RIGHT, 0.35), 1.0)
	s.limb(Vector3(0, 0.085, 0), Vector3(0, 0.098, 0), 0.0020, 0.0016, TokenLooks.INK, true, 5)
	s.drop(Vector3(0, 0.094, 0), Vector3(0, 0.140, 0), 0.0125, 0.0125, MeshKit.glow(Color("ffc766"), 0.9))


## What somebody reads from, and what the one who asks holds on to.
static func paper(s: Soft) -> void:
	var rows: Array = []
	for i in 7:
		var y := i / 6.0
		var line: Array[Vector3] = []
		for j in 5:
			var x := (j - 2) / 2.0
			line.append(Vector3(x * 0.105, 0.29 * y - 0.05, 0.020 * sin(y * 5.0) + 0.012 * x * x))
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return Color("fff6e2"), Vector3(0, 0.1, -2.0), false, true)
	for i in 6:
		var y := 0.20 - i * 0.034
		var wide := 0.070 - 0.026 * float(i % 3 == 2)
		for side: float in [1.0, -1.0]:
			s.limb(Vector3(-0.070, y, 0.020 * sin((y + 0.05) / 0.29 * 5.0) + 0.0075 + 0.0035 * side), Vector3(-0.070 + wide * 2.0, y, 0.020 * sin((y + 0.05) / 0.29 * 5.0) + 0.0075 + 0.0035 * side), 0.0028, 0.0028, Color("7b6b78"), true, 5)


## The card on the sign, once a party is booked.
static func note() -> ArrayMesh:
	return made("note", func(s: Soft) -> void:
		PresentLooks.round_box(s, Vector3(0, -0.20, 0), Vector3(0.70, 0.40, 0.016), 0.007, Color("fff6e2"))
		for x: float in [-0.24, 0.24]:
			s.limb(Vector3(x, 0.18, 0.0), Vector3(x, 0.285, 0.0), 0.006, 0.006, Color("f6e7c8"), false, 6)
			s.ball(Vector3(x, 0.178, 0.0), Vector3(0.018, 0.018, 0.018), TokenLooks.BRASS, Basis.IDENTITY, 7)
		for i in 10:
			s.ball(Vector3(-0.306 + i * 0.068, -0.195, 0.004), Vector3(0.024, 0.020, 0.009), COLS[i % COLS.size()], Basis.IDENTITY, 6))


# ------------------------------------------------------------------ the big boat

static func boat() -> ArrayMesh:
	return made("boat", func(s: Soft) -> void:
		var small := MeshKit.new()
		NeighbourLooks._boat(small)
		for i in small.verts.size():
			var tint: Color = small.cols[i]
			s.verts.append(small.verts[i] * Vector3(1.55, 1.18, 2.42))
			s.norms.append(small.norms[i])
			s.cols.append(Color("c9705e") if tint.is_equal_approx(NeighbourLooks.RED) else tint)
		# Three hoops with a striped roof over them.
		var ends := [-2.02, 2.02]
		for z: float in [-2.0, -0.02, 1.98]:
			for x: float in [-1.0, 1.0]:
				s.limb(Vector3(x * 1.00, 0.55, z), Vector3(x * 1.04, 1.98, z), 0.040, 0.034, TokenLooks.HONEY, true, 9)
		var stripes := 11
		for j in stripes:
			var z0 := lerpf(ends[0] - 0.12, ends[1] + 0.12, j / float(stripes))
			var z1 := lerpf(ends[0] - 0.12, ends[1] + 0.12, (j + 1) / float(stripes))
			var c: Color = COLS[4] if j % 2 == 0 else COLS[2]
			var rows: Array = []
			for z: float in [z0, z1]:
				var line: Array[Vector3] = []
				for i in 13:
					var a := PI * i / 12.0
					line.append(Vector3(cos(a) * 1.13, 1.93 + sin(a) * 0.36, z))
				rows.append(line)
			s.sheet(rows, func(_i: int, _j: int) -> Color: return c, Vector3(0, 0.6, (z0 + z1) * 0.5), false, true)
			for x: float in [-1.0, 1.0]:
				s.ball(Vector3(x * 1.13, 1.90, (z0 + z1) * 0.5), Vector3(0.022, 0.085, (z1 - z0) * 0.47), c, Basis.IDENTITY, 7)
		for z: float in ends:
			for x: float in [-0.62, 0.0, 0.62]:
				s.limb(Vector3(x, 1.94 + 0.30 * (1.0 - absf(x) * 0.6), z), Vector3(x, 1.78, z), 0.007, 0.007, TokenLooks.DARK, false, 5)
				s.ball(Vector3(x, 1.70, z), Vector3(0.085, 0.095, 0.085), MeshKit.glow(COLS[1], 0.55), Basis.IDENTITY, 9)
		# A garland along each side.
		for x: float in [-1.0, 1.0]:
			for k in 2:
				var from := Vector3(x * 1.06, 1.60, -2.0 + k * 2.0)
				var bits := 9
				for i in bits:
					var a := from + Vector3(0, along(2.0, i / float(bits)).y * 1.3, 2.0 * i / bits)
					var b := from + Vector3(0, along(2.0, (i + 1) / float(bits)).y * 1.3, 2.0 * (i + 1) / bits)
					s.limb(a, b, 0.008, 0.008, Color("f6e7c8"), false, 5)
					if i > 0:
						s.drop(a, a - Vector3.UP * 0.17, 0.070, 0.012, COLS[(i + k) % COLS.size()], true, Vector3.RIGHT))
