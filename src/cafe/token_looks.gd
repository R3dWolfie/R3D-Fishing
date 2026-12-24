class_name TokenLooks
## What the regulars bring, round and small. Each stands on y 0 and looks along +Z. The three for
## the wall are no bigger than a picture card, so they hang the same way (NightCards.SIZE).

const OAK := Color("b57a52")
const DARK := Color("7a4a3c")
const HONEY := Color("dca26c")
const BRASS := Color("dba84f")
const CREAM := Color("fff2d8")
const INK := Color("4b3640")
const RED := Color("d9604f")
const SEA := Color("8fc7cc")
const CARAMEL := Color("a55e30")
const CUSTARD := Color("f4cf84")
const YOLK := Color("f2bb4c")
const WATER := 0.122                    # how high the water stands in the glass
const HIGH := 0.52                      # as tall as a card

static var _meshes := {}
static var _skin: ShaderMaterial


static func made(key: String, fill: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var s := Soft.new()
		fill.call(s)
		_meshes[key] = s.commit()
	return _meshes[key]


static func skin() -> ShaderMaterial:
	if _skin == null:
		_skin = ShaderMaterial.new()
		_skin.shader = preload("res://shaders/keepsake.gdshader")
	return _skin


## Something turned on a lathe. `profile` is [height, radius], the outside on its right hand on the
## way up, so the same line walked backwards is the inside of a horn. One colour for each step.
static func turn(s: Soft, to: Variant, profile: Array, paint: Callable, sides := 24, wave := Callable()) -> void:
	var place: Transform3D = to if to is Transform3D else Transform3D(Basis.IDENTITY, to)
	var rows := profile.size()
	var at := func(i: int, j: int) -> Vector3:
		var p: Array = profile[i]
		var a := TAU * j / sides
		var r: float = p[1] + (wave.call(a, p) if wave.is_valid() else 0.0)
		return Vector3(cos(a) * r, p[0], sin(a) * r)
	var points: Array = []
	var norms: Array = []
	for i in rows:
		var up: Array = profile[mini(i + 1, rows - 1)]
		var down: Array = profile[maxi(i - 1, 0)]
		var line := PackedVector3Array()
		var out := PackedVector3Array()
		for j in sides + 1:
			var a := TAU * j / sides
			var n := Vector3(cos(a) * (up[0] - down[0]), down[1] - up[1], sin(a) * (up[0] - down[0]))
			if wave.is_valid() and float(profile[i][1]) > 0.001 and n.length_squared() > 1e-10:
				var bent: Vector3 = (at.call(i, j + 1) - at.call(i, j - 1)).cross(at.call(mini(i + 1, rows - 1), j) - at.call(maxi(i - 1, 0), j))
				n = bent if bent.dot(n) > 0.0 else -bent
			line.append(place * (at.call(i, j) as Vector3))
			out.append((place.basis * n).normalized())
		points.append(line)
		norms.append(out)
	for i in rows - 1:
		for j in sides:
			var c: Color = paint.call(i, j)
			for t: Array in [[i, j, i, j + 1, i + 1, j + 1], [i, j, i + 1, j + 1, i + 1, j]]:
				var p: Vector3 = points[t[0]][t[1]]
				var q: Vector3 = points[t[2]][t[3]]
				var r: Vector3 = points[t[4]][t[5]]
				var face := (r - p).cross(q - p)
				if face.length_squared() < 1e-16:
					continue
				var n0: Vector3 = norms[t[0]][t[1]]
				var n1: Vector3 = norms[t[2]][t[3]]
				var n2: Vector3 = norms[t[4]][t[5]]
				if face.dot(n0 + n1 + n2) < 0.0:
					var swap := q
					q = r
					r = swap
					swap = n1
					n1 = n2
					n2 = swap
				s.verts.append_array([p, q, r])
				s.norms.append_array([n0, n1, n2])
				s.cols.append_array([c, c, c])


## A flat round plate with a soft edge.
static func disc(s: Soft, at: Vector3, r: float, high: float, c: Color, sides := 24) -> void:
	turn(s, at, [[0.0, 0.0001], [0.0, r * 0.94], [high * 0.3, r], [high * 0.7, r], [high, r * 0.94], [high, 0.0001]], func(_i: int, _j: int) -> Color: return c, sides)


# ------------------------------------------------------------------ Oskar's float

## `whole` leaves nothing for the glass pane or the shader, for the pack and the paw.
static func jar(s: Soft) -> void:
	disc(s, Vector3.ZERO, 0.108, 0.022, DARK, 26)
	disc(s, Vector3(0, 0.020, 0), 0.096, 0.008, HONEY, 26)
	# The water, with a lighter edge where it touches the glass.
	turn(s, Vector3(0, 0.030, 0), [[0.0, 0.0001], [0.0, 0.066], [0.010, 0.073], [WATER - 0.034, 0.077], [WATER - 0.030, 0.0001]],
		func(i: int, _j: int) -> Color: return SEA.lightened(0.30) if i == 3 else SEA.darkened(0.04 * (3 - i)), 24)
	s.ring(Vector3(0, WATER - 0.001, 0), Vector2(0.074, 0.074), 0.0035, SEA.lightened(0.5), Basis.IDENTITY, 0.7)


static func glass(s: Soft) -> void:
	var rows: Array = []
	for p: Array in [[0.032, 0.074], [0.040, 0.081], [0.100, 0.086], [0.172, 0.090], [0.178, 0.0905]]:
		var line: Array[Vector3] = []
		for j in 24:
			line.append(Vector3(cos(TAU * j / 24.0) * p[1], p[0], sin(TAU * j / 24.0) * p[1]))
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return Color("e6fbff"), Vector3(0, 0.1, 0), true, false)


static func rim(s: Soft) -> void:
	s.ring(Vector3(0, 0.178, 0), Vector2(0.090, 0.090), 0.0042, Color("eefcfc"), Basis.IDENTITY, 0.9)


## Red over white, a stick through it and a tooth mark. Its middle floats on the water.
static func float_(s: Soft, at := Vector3(0, WATER + 0.018, 0)) -> void:
	var rows: Array = []
	for i in 13:
		var a := PI * i / 12.0
		rows.append([-cos(a) * 0.060, maxf(0.0001, sin(a) * 0.053)])
	turn(s, at, rows, func(i: int, _j: int) -> Color: return Color("fff6e6") if i < 6 else RED, 22)
	s.ring(at + Vector3.UP * 0.002, Vector2(0.0515, 0.0515), 0.0052, INK.lightened(0.12), Basis.IDENTITY, 0.8)
	s.limb(at + Vector3(0, 0.050, 0), at + Vector3(0, 0.128, 0), 0.0085, 0.0060, OAK, true, 8)
	s.ball(at + Vector3(0, 0.133, 0), Vector3(0.0115, 0.0115, 0.0115), CREAM, Basis.IDENTITY, 6)
	# Where the cod had it: two rows of small dents.
	for i in 4:
		var turn_ := Basis(Vector3.UP, -0.42 + i * 0.28) * Basis(Vector3.RIGHT, -0.50 - 0.10 * absf(i - 1.5))
		s.ball(at + turn_ * Vector3(0, 0, 0.0545), Vector3(0.0055, 0.0085, 0.0030), Color("fbd9cf"), turn_, 5)


# ------------------------------------------------------------------ Gus' small foghorn

static func horn(s: Soft) -> void:
	PresentLooks.round_box(s, Vector3(0.0, 0.0, 0), Vector3(0.34, 0.044, 0.17), 0.020, OAK)
	PresentLooks.round_box(s, Vector3(0.0, 0.040, 0), Vector3(0.29, 0.014, 0.125), 0.007, HONEY)
	for x: float in [-0.095, 0.070]:
		s.limb(Vector3(x, 0.05, 0), Vector3(x, 0.118 if x < 0.0 else 0.112, 0), 0.017, 0.013, BRASS.darkened(0.16), true, 10)
	bell(s, Transform3D(Basis(Vector3.UP, -0.34), Vector3(0.0, 0.150, 0.0)))
	# A little plate on the front, and the ring Gus hung it by.
	s.ball(Vector3(0.0, 0.024, 0.086), Vector3(0.052, 0.012, 0.004), BRASS, Basis.IDENTITY, 7)


static func bell(s: Soft, to: Transform3D) -> void:
	# Along its own Y: a round mouthpiece, a pipe that gets fatter, and a wide mouth.
	var along := to * Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3.ZERO)
	var pipe: Array = [[-0.215, 0.026], [-0.205, 0.030], [-0.192, 0.024], [-0.180, 0.014], [-0.120, 0.0155], [-0.050, 0.021], [0.015, 0.031], [0.070, 0.047], [0.112, 0.070], [0.140, 0.095], [0.154, 0.112]]
	var inside: Array = [[0.154, 0.108], [0.136, 0.086], [0.108, 0.062], [0.070, 0.040], [0.030, 0.0001]]
	turn(s, along, pipe, func(i: int, _j: int) -> Color: return BRASS.lightened(0.10) if i in [0, 1, 9] else BRASS, 28)
	turn(s, along, inside, func(i: int, _j: int) -> Color: return DARK.lerp(BRASS, 0.72 - 0.2 * i), 28)
	var lip := to.basis * Basis(Vector3.BACK, PI * 0.5)
	s.ring(to * Vector3(0.155, 0, 0), Vector2(0.110, 0.110), 0.0062, BRASS.lightened(0.16), lip, 1.0)
	s.ring(to * Vector3(-0.216, 0, 0), Vector2(0.021, 0.021), 0.0052, DARK, lip, 1.0)
	s.ball(to * Vector3(-0.215, 0, 0), Vector3(0.004, 0.017, 0.017), INK, to.basis, 6)
	for x: float in [-0.095, 0.070]:
		s.ring(to * Vector3(x, 0, 0), Vector2(0.020, 0.020) if x < 0.0 else Vector2(0.050, 0.050), 0.0065, DARK, lip, 1.0)


# ------------------------------------------------------------------ Rolo's china pudding

static func pudding_plate(s: Soft) -> void:
	turn(s, Vector3.ZERO, [[0.0, 0.0001], [0.0, 0.082], [0.006, 0.090], [0.016, 0.140], [0.024, 0.158], [0.029, 0.156], [0.021, 0.135], [0.013, 0.092], [0.012, 0.0001]],
		func(i: int, _j: int) -> Color: return Color("7fa6c9") if i == 4 else Color("fffaf0"), 28)


static func pudding(s: Soft) -> void:
	var flute := func(a: float, p: Array) -> float: return cos(a * 9.0) * 0.0065 * smoothstep(0.012, 0.03, p[0]) * (1.0 - smoothstep(0.10, 0.128, p[0]))
	turn(s, Vector3(0, 0.012, 0), [[0.0, 0.0001], [0.0, 0.094], [0.014, 0.107], [0.032, 0.108], [0.060, 0.099], [0.088, 0.088], [0.106, 0.080], [0.120, 0.070], [0.129, 0.052], [0.131, 0.0001]],
		func(i: int, j: int) -> Color: return CUSTARD.lerp(YOLK, 0.25 * float(i < 3)) if i < 5 or i == 5 and j % 4 > 1 else CARAMEL, 36, flute)
	# Caramel that ran down between the ribs.
	for i in 5:
		var a := i * TAU / 5.0 + 0.5
		var out := Vector3(cos(a), 0, sin(a))
		var low := 0.050 + 0.016 * (i % 3)
		s.limb(out * 0.080 + Vector3.UP * 0.120, out * (0.104 - (low - 0.03) * 0.12) + Vector3.UP * low, 0.0135, 0.0125, CARAMEL, true, 8)
	# A shine that says china, not custard.
	for i in 3:
		var turn_ := Basis(Vector3.UP, 0.62 + i * 0.16)
		s.ball(turn_ * Vector3(0, 0.112 - i * 0.020, 0.0925 + i * 0.0045), Vector3(0.006, 0.017 - 0.004 * i, 0.003), Color("fffdf4"), turn_ * Basis(Vector3.RIGHT, -0.38), 5)
	# The cherry, and more glue than it needed.
	s.ball(Vector3(0.010, 0.146, 0.006), Vector3(0.032, 0.007, 0.030), Color("fbf4e2"), Basis.IDENTITY, 7)
	s.ball(Vector3(0.034, 0.141, 0.024), Vector3(0.012, 0.007, 0.010), Color("fbf4e2"), Basis.IDENTITY, 6)
	s.ball(Vector3(0.006, 0.172, 0.004), Vector3(0.030, 0.028, 0.030), Color("c93a48"), Basis.IDENTITY, 9)
	s.ball(Vector3(0.016, 0.186, 0.022), Vector3(0.006, 0.008, 0.004), Color("ffe6e2"), Basis(Vector3.RIGHT, -0.5), 5)
	s.chain([Vector3(0.004, 0.196, 0.002), Vector3(0.010, 0.222, -0.004), Vector3(0.024, 0.242, -0.008)], [0.0040, 0.0034, 0.0042], func(_i: int) -> Color: return Color("6f8a4a"))


# ------------------------------------------------------------------ Minnow's ribbon, on a little board

const ROSE := Vector3(0, 0.335, 0.030)

static func ribbon_board(s: Soft) -> void:
	var half := Vector2(0.170, 0.235)
	NightCards._plate(s, Vector2(0, HIGH * 0.5), half, 0.075, -0.018, 0.004, HONEY)
	_edge(s, half, 0.075, 0.018, OAK)


static func _edge(s: Soft, half: Vector2, r: float, thick: float, c: Color) -> void:
	var line := NightCards._round(half, r, 7)
	for i in line.size():
		var a := line[i]
		var b := line[(i + 1) % line.size()]
		var over := (b - a).normalized() * 0.002
		s.limb(Vector3(a.x - over.x, a.y - over.y + HIGH * 0.5, -0.006), Vector3(b.x + over.x, b.y + over.y + HIGH * 0.5, -0.006), thick, thick, c, false, 9)


static func rosette(s: Soft) -> void:
	for ring_ in 2:
		var n := 18 - ring_ * 4
		for i in n:
			var a := TAU * (i + 0.5 * ring_) / n
			var out := Vector3(cos(a), sin(a), 0)
			s.drop(ROSE + out * (0.128 - ring_ * 0.026) + Vector3.BACK * 0.010 * ring_, ROSE + out * 0.030 + Vector3.BACK * (0.004 + 0.010 * ring_), 0.027, 0.012, [YOLK, Color("fff0c4")][(i + ring_) % 2], true, Vector3.BACK)
	disc_up(s, ROSE + Vector3.BACK * 0.014, 0.078, 0.014, CREAM)
	s.ring(ROSE + Vector3.BACK * 0.029, Vector2(0.076, 0.076), 0.0055, YOLK.darkened(0.12), Basis(Vector3.RIGHT, PI * 0.5), 0.8)
	# The egg, with a crack nobody mentions.
	s.ball(ROSE + Vector3(0, 0.022, 0.034), Vector3(0.026, 0.033, 0.013), Color("f6d9bd"), Basis.IDENTITY, 9)
	var crack: Array = [Vector3(-0.018, 0.026, 0), Vector3(-0.006, 0.019, 0), Vector3(0.004, 0.028, 0), Vector3(0.017, 0.021, 0)]
	for i in 3:
		var a: Vector3 = crack[i]
		var b: Vector3 = crack[i + 1]
		s.limb(ROSE + Vector3(a.x, a.y, 0.0475 - absf(a.x) * 0.22), ROSE + Vector3(b.x, b.y, 0.0475 - absf(b.x) * 0.22), 0.0018, 0.0018, DARK, true, 5)


static func disc_up(s: Soft, at: Vector3, r: float, thick: float, c: Color) -> void:
	var rows: Array = []
	for p: Array in [[0.0, 0.0001], [0.0, r], [thick * 0.6, r], [thick, r * 0.93], [thick, 0.0001]]:
		var line: Array[Vector3] = []
		for j in 28:
			line.append(at + Vector3(cos(TAU * j / 28.0) * p[1], sin(TAU * j / 28.0) * p[1], p[0]))
		rows.append(line)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return c, at + Vector3.BACK * thick * 0.4, true, false)


static func ribbon_tails(s: Soft) -> void:
	for side: float in [-1.0, 1.0]:
		var rows: Array = []
		for i in 9:
			var y := i / 8.0
			var mid := Vector2(side * (0.030 + 0.030 * y), 0.300 - 0.225 * y)
			var line: Array[Vector3] = []
			for j in 5:
				var x := (j - 2) / 2.0
				var notch := 0.030 * absf(x) if i == 8 else 0.0      # a swallow's tail
				line.append(Vector3(mid.x + x * 0.030, mid.y - notch + (0.018 if i == 8 else 0.0), 0.018 + 0.006 * sin(x * 2.0 + y * 3.0) + 0.012 * y))
			rows.append(line)
		s.sheet(rows, func(_i: int, j: int) -> Color: return YOLK if j in [1, 2] else Color("fff0c4"), Vector3(0, 0.2, -1.0), false, true)


# ------------------------------------------------------------------ Juno's map

static func map(s: Soft) -> void:
	var z := 0.0112
	var put := func(lift: float) -> Callable: return func(x: float, y: float) -> Vector3: return Vector3(x, y + HIGH * 0.5, z + lift * 0.0007)
	var back := Vector3(0, HIGH * 0.5, -1.0)
	var blot := func(at: Vector2, size: Vector2, c: Color, lift: float, turn_ := 0.0, shape := Soft.BLOTCH) -> void: s.stamp(put.call(lift), at, size, c, back, shape, turn_)
	var pen := func(points: Array, r: float, c: Color, lift := 5.0) -> void:
		for i in points.size() - 1:
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			s.limb(Vector3(a.x, a.y + HIGH * 0.5, z + lift * 0.0007), Vector3(b.x, b.y + HIGH * 0.5, z + lift * 0.0007), r, r, c, true, 5)
	# The sea, and lines round the deep parts.
	NightCards._plate(s, Vector2(0, HIGH * 0.5), Vector2(0.262, 0.202), 0.035, 0.0102, z, Color("b3d6cf"))
	for ring_: Array in [[Vector2(0.075, -0.085), Vector2(0.105, 0.075), Color("98c6c6"), 1.0], [Vector2(0.080, -0.088), Vector2(0.074, 0.050), Color("78adb8"), 2.0], [Vector2(0.084, -0.090), Vector2(0.040, 0.027), Color("55889e"), 3.0]]:
		blot.call(ring_[0], ring_[1], ring_[2], ring_[3], 0.4)
	# The isles, each with a line of beach.
	for isle: Array in [[Vector2(-0.150, 0.080), Vector2(0.070, 0.052), 0.3], [Vector2(-0.030, 0.130), Vector2(0.036, 0.026), 1.4], [Vector2(0.170, 0.105), Vector2(0.050, 0.040), 2.2], [Vector2(-0.115, -0.090), Vector2(0.052, 0.036), 2.9]]:
		blot.call(isle[0], isle[1] + Vector2.ONE * 0.012, Color("93c3bb"), 1.4, isle[2])
		blot.call(isle[0], isle[1], Color("e6c988"), 2.4, isle[2])
		blot.call(isle[0] + Vector2(0.002, 0.004), isle[1] * 0.74, Color("94b265"), 3.4, isle[2])
	for tree: Vector2 in [Vector2(-0.168, 0.086), Vector2(-0.146, 0.098), Vector2(-0.150, 0.068), Vector2(0.176, 0.112), Vector2(-0.112, -0.084)]:
		blot.call(tree, Vector2(0.010, 0.011), Color("5f8450"), 4.6, 0.0, Soft.OVAL)
	# The one that is soup: a round splash with drops, and the ring the bowl left.
	blot.call(Vector2(0.058, 0.040), Vector2(0.037, 0.030), Color("b9783f"), 2.4, 0.9)
	blot.call(Vector2(0.056, 0.042), Vector2(0.026, 0.020), Color("cf9250"), 3.3, 0.9)
	for d: Array in [[Vector2(0.104, 0.060), 0.007], [Vector2(0.112, 0.036), 0.0045], [Vector2(0.018, 0.012), 0.006]]:
		blot.call(d[0], Vector2.ONE * float(d[1]), Color("b9783f"), 3.0, 0.0, Soft.OVAL)
	var round_: Array = []
	for i in 15:
		round_.append(Vector2(0.140, 0.012) + Vector2.from_angle(0.5 + i * 0.33) * 0.042)
	pen.call(round_, 0.0022, Color("d8b58a"), 1.6)
	# The pier with its posts, and a dotted way out to the hole.
	pen.call([Vector2(-0.095, 0.045), Vector2(-0.052, 0.014)], 0.0045, OAK)
	for i in 5:
		var at := Vector2(-0.092, 0.043).lerp(Vector2(-0.054, 0.015), i / 4.0)
		pen.call([at + Vector2(0.007, 0.009), at - Vector2(0.007, 0.009)], 0.0024, DARK, 6.0)
	for i in 8:
		var at := Vector2(-0.038, 0.004).cubic_interpolate(Vector2(0.070, -0.074), Vector2(-0.10, 0.06), Vector2(0.10, -0.2), i / 8.0)
		blot.call(at, Vector2(0.0052, 0.0034), RED, 5.0, -0.7, Soft.OVAL)
	for x: float in [-1.0, 1.0]:
		pen.call([Vector2(0.084 - 0.011 * x, -0.101), Vector2(0.084 + 0.011 * x, -0.079)], 0.0032, RED, 6.0)
	# The good ruler, drawn where it lies.
	pen.call([Vector2(0.128, -0.128), Vector2(0.186, -0.104)], 0.0062, YOLK, 5.0)
	for i in 4:
		var at := Vector2(0.134, -0.1255).lerp(Vector2(0.180, -0.1065), i / 3.0)
		pen.call([at, at + Vector2(-0.0022, 0.0052)], 0.0011, INK, 13.0)
	# North.
	var north := Vector2(0.212, -0.150)
	for i in 4:
		var dir := Vector2.from_angle(PI * 0.5 * i)
		s.drop(Vector3(north.x, north.y + HIGH * 0.5, z + 0.002), Vector3(north.x + dir.x * 0.034, north.y + dir.y * 0.034 + HIGH * 0.5, z + 0.002), 0.0085, 0.003, RED if i == 1 else INK.lightened(0.25), false, Vector3.BACK)


# ------------------------------------------------------------------ Barnaby's keys

const KEYS := [-0.212, -0.106, 0.0, 0.106, 0.212]
const KEY_TOP := 0.405

static func rack(s: Soft) -> void:
	PresentLooks.round_box(s, Vector3(0, 0.215, 0.0), Vector3(0.63, 0.235, 0.034), 0.016, DARK)
	PresentLooks.round_box(s, Vector3(0, 0.398, 0.016), Vector3(0.585, 0.034, 0.030), 0.013, OAK)
	for x: float in [-0.29, 0.29]:
		s.ball(Vector3(x, 0.415, 0.030), Vector3(0.012, 0.012, 0.008), BRASS, Basis.IDENTITY, 6)


## One white key with a brass hook at its end. It hangs from its top, so it can be pressed.
static func white(s: Soft, chipped := false) -> void:
	PresentLooks.round_box(s, Vector3(0, -0.225, 0.012), Vector3(0.099, 0.225, 0.030), 0.011, Color("fff7e4"))
	s.limb(Vector3(0, -0.196, 0.024), Vector3(0, -0.196, 0.040), 0.013, 0.011, BRASS, true, 9)
	s.chain([Vector3(0, -0.196, 0.040), Vector3(0, -0.226, 0.046), Vector3(0, -0.250, 0.064), Vector3(0, -0.246, 0.088), Vector3(0, -0.222, 0.098)], [0.0085, 0.0085, 0.0085, 0.0085, 0.0080], func(_i: int) -> Color: return BRASS)
	s.ball(Vector3(0, -0.216, 0.099), Vector3(0.0135, 0.0135, 0.0135), BRASS.lightened(0.15), Basis.IDENTITY, 7)
	if chipped:
		s.ball(Vector3(0.043, -0.218, 0.0265), Vector3(0.012, 0.010, 0.004), Color("d9b48c"), Basis.IDENTITY, 6)


static func black(s: Soft) -> void:
	PresentLooks.round_box(s, Vector3(0, -0.125, 0.034), Vector3(0.052, 0.125, 0.034), 0.012, INK)
	s.ball(Vector3(0, -0.108, 0.067), Vector3(0.015, 0.010, 0.004), INK.lightened(0.16), Basis.IDENTITY, 6)


# ------------------------------------------------------------------ all in one, for the pack, the paw and the ghost

static func whole(s: Soft, who: String) -> void:
	match who:
		"oskar":
			jar(s)
			float_(s)
			rim(s)
		"gus":
			horn(s)
		"rolo":
			pudding_plate(s)
			pudding(s)
		"minnow":
			ribbon_board(s)
			ribbon_tails(s)
			rosette(s)
		"barnaby":
			rack(s)
			for i in 5:
				var one := Soft.new()
				white(one, i == 3)
				_onto(s, one, Vector3(KEYS[i], KEY_TOP, 0))
			for x: float in [-0.159, -0.053, 0.159]:
				var one := Soft.new()
				black(one)
				_onto(s, one, Vector3(x, KEY_TOP, 0))
		"juno":
			map(s)


static func _onto(s: Soft, one: Soft, at: Vector3) -> void:
	s.verts.append_array(Transform3D(Basis.IDENTITY, at) * one.verts)
	s.norms.append_array(one.norms)
	s.cols.append_array(one.cols)
