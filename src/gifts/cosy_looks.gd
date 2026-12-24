class_name CosyLooks
## The cosy things, round and soft. Each faces its own +Z and stands on y 0.

const OAK := Color("b9764f")
const DARK := Color("7a4a3c")
const HONEY := Color("dca26c")
const GOLD := Color("e2b45f")
const MILK := Color("fbe9c6")
const CORAL := Color("e08f7a")
const TEAL := Color("5a9c93")
const LEAF := Color("7fa65f")
const LILAC := Color("ab92c4")
const BLUSH := Color("f3b9a6")
const INK := Color("5b3a2a")
const LABELS := [Color("e8806e"), Color("6fa8c9"), Color("a993d4"), Color("f2bd58")]      # one for each record
const HORN := [[Vector3(-0.02, 0.23, -0.17), 0.026], [Vector3(-0.02, 0.36, -0.205), 0.030], [Vector3(-0.015, 0.49, -0.19), 0.046], [Vector3(-0.005, 0.60, -0.125), 0.080], [Vector3(0.0, 0.67, -0.035), 0.140], [Vector3(0.0, 0.705, 0.05), 0.205], [Vector3(0.0, 0.72, 0.105), 0.262]]
const SEA := 0.108                       # how high the sea stands in the bottle
const SHELL_AT := Vector3(0, 1.17, 0.03)
const SHELL := Vector3(0.91, 0.87, 0.78)
const SWING := 2.16                      # where the hanging chair hangs from


## A flat round cushion: like a ball, but squarer at the edge, with a seam.
static func pad(s: Soft, at: Vector3, size: Vector3, c: Color, turn := Basis.IDENTITY, square := 0.62) -> void:
	var rows: Array = []
	for i in 9:
		var tilt := PI * i / 8.0
		var line: Array[Vector3] = []
		for j in 20:
			var a := TAU * j / 20.0
			var p := Vector3(sin(tilt) * cos(a), cos(tilt), sin(tilt) * sin(a))
			p = Vector3(signf(p.x) * pow(absf(p.x), square), signf(p.y) * pow(absf(p.y), 0.72), signf(p.z) * pow(absf(p.z), square))
			line.append(at + turn * (p * size * 0.5))
		rows.append(line)
	s.sheet(rows, func(i: int, _j: int) -> Color: return c.lightened(0.04).lerp(c.darkened(0.13), smoothstep(1.0, 7.0, float(i))), at, true, false)


## A flat round plate, one across and one tall.
static func _disc() -> Array:
	return Soft._turned("gift_disc", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.98), Vector2(0.5, 1.0), Vector2(1.0, 0.98), Vector2(1.0, 0.0)]), 28)


# ------------------------------------------------------------------ the record player

static func record_player(s: Soft) -> void:
	for x: float in [-0.19, 0.19]:
		for z: float in [-0.15, 0.15]:
			s.ball(Vector3(x, 0.03, z), Vector3(0.042, 0.034, 0.042), DARK, Basis.IDENTITY, 6)
	PresentLooks.round_box(s, Vector3(0, 0.045, 0), Vector3(0.54, 0.155, 0.46), 0.048, OAK)
	PresentLooks.round_box(s, Vector3(0, 0.185, 0), Vector3(0.50, 0.030, 0.42), 0.014, HONEY)
	# Two brass knobs and a shell on the front.
	for x: float in [-0.17, 0.17]:
		s.ball(Vector3(x, 0.115, 0.232), Vector3(0.024, 0.024, 0.018), GOLD, Basis.IDENTITY, 6)
	for i in 5:
		var a := (i - 2) * 0.36
		s.drop(Vector3(sin(a) * 0.050, 0.095 + cos(a) * 0.050, 0.233), Vector3(0, 0.088, 0.234), 0.017, 0.010, BLUSH if i % 2 else MILK, false, Vector3.BACK)
	# The plate the record lies on.
	s.add(_disc(), Transform3D(Basis.from_scale(Vector3(0.182, 0.016, 0.182)), Vector3(0.035, 0.214, 0.03)), GOLD.darkened(0.12))
	# The arm, from its post at the back over the edge of the record.
	s.limb(Vector3(0.212, 0.21, -0.12), Vector3(0.212, 0.285, -0.12), 0.020, 0.016, GOLD)
	s.chain([Vector3(0.212, 0.285, -0.12), Vector3(0.205, 0.300, -0.02), Vector3(0.165, 0.292, 0.055), Vector3(0.128, 0.262, 0.082)], [0.012, 0.011, 0.010, 0.010], func(_i: int) -> Color: return GOLD.lightened(0.1))
	s.ball(Vector3(0.124, 0.254, 0.085), Vector3(0.022, 0.016, 0.026), DARK, Basis(Vector3.UP, 0.7), 6)
	# The crank at the side.
	s.limb(Vector3(0.27, 0.12, 0.03), Vector3(0.325, 0.12, 0.03), 0.011, 0.011, GOLD)
	s.limb(Vector3(0.325, 0.12, 0.03), Vector3(0.325, 0.185, 0.065), 0.011, 0.011, GOLD)
	s.ball(Vector3(0.342, 0.19, 0.068), Vector3(0.030, 0.020, 0.020), CORAL, Basis.IDENTITY, 6)


## A sea shell that grew into a horn.
static func horn(s: Soft) -> void:
	var rows: Array = []
	var inner: Array = []
	var around := 48
	for i in HORN.size():
		var at: Vector3 = HORN[i][0]
		var ahead: Vector3 = (HORN[mini(i + 1, HORN.size() - 1)][0] - HORN[maxi(i - 1, 0)][0]).normalized()
		var side := Vector3.RIGHT
		var up := ahead.cross(side).normalized() * -1.0
		var ribs := smoothstep(0.05, 0.26, float(HORN[i][1]))
		var line: Array[Vector3] = []
		var deep: Array[Vector3] = []
		for j in around:
			var a := TAU * j / around
			var wave := cos(a * 8.0)
			var r: float = HORN[i][1] * (1.0 + 0.075 * wave * ribs)
			var out := side * cos(a) + up * sin(a)
			line.append(at + out * r + ahead * 0.030 * maxf(0.0, wave) * ribs * ribs)
			deep.append(at + out * (r - 0.012) + ahead * (0.030 * maxf(0.0, wave) * ribs * ribs + (0.004 if i == HORN.size() - 1 else 0.0)))
		rows.append(line)
		inner.append(deep)
	var tones := [CORAL.darkened(0.06), CORAL, CORAL.lightened(0.10), BLUSH, MILK]
	# Piece by piece, because it bends: each bit's inside is somewhere else.
	for i in rows.size() - 1:
		s.sheet([rows[i], rows[i + 1]], func(_i: int, j: int) -> Color: return tones[clampi(i - 1 + (1 if (j / 3) % 2 else 0), 0, 4)], (HORN[i][0] + HORN[i + 1][0]) * 0.5, true, false)
	# The inside is seen from the front: pale and rosy, darker down the throat.
	var throat: Array = []
	for i in range(inner.size() - 1, 2, -1):
		throat.append(inner[i])
	var middle: Array[Vector3] = []
	middle.resize(around)
	middle.fill((HORN[3][0] as Vector3).lerp(HORN[2][0], 0.4))
	throat.append(middle)
	s.sheet(throat, func(i: int, j: int) -> Color:
		var c := Color("ffe6dc").lerp(Color("b8604f"), clampf(i / 4.0, 0.0, 1.0))
		return c.lightened(0.05) if (j / 3) % 2 else c, Vector3(0, 0.80, 0.9), true, true)
	var lip: Array = []
	for j in around + 1:
		lip.append((rows[-1][j % around] + inner[-1][j % around]) * 0.5)
	for j in around:
		s.limb(lip[j], lip[j].lerp(lip[j + 1], 1.12), 0.0105, 0.0105, MILK, false, 6)
	s.ring(HORN[0][0] + Vector3(0, -0.012, 0.0), Vector2(0.034, 0.034), 0.012, GOLD, Basis.IDENTITY, 1.0)


static func record(tune: int) -> ArrayMesh:
	return GiftThings.part("record%d" % tune, func() -> ArrayMesh:
		var s := Soft.new()
		var c := Color("4b3650")
		s.add(_disc(), Transform3D(Basis.from_scale(Vector3(0.170, 0.012, 0.170)), Vector3.ZERO), c)
		for r: float in [0.150, 0.122, 0.096]:
			s.ring(Vector3(0, 0.0115, 0), Vector2(r, r), 0.0045, c.lightened(0.13), Basis.IDENTITY, 0.5)
		s.add(_disc(), Transform3D(Basis.from_scale(Vector3(0.060, 0.006, 0.060)), Vector3(0, 0.0105, 0)), LABELS[tune])
		# Something to see it turn by.
		s.ball(Vector3(0.036, 0.0165, 0), Vector3(0.012, 0.004, 0.012), MILK, Basis.IDENTITY, 5)
		s.ball(Vector3(-0.115, 0.0125, 0.03), Vector3(0.024, 0.003, 0.010), c.lightened(0.34), Basis(Vector3.UP, 0.5), 5)
		s.ball(Vector3(0, 0.018, 0), Vector3(0.009, 0.012, 0.009), GOLD, Basis.IDENTITY, 5)
		return s.commit())


## One note that drifts out of the horn.
static func note(which: int) -> ArrayMesh:
	return GiftThings.part("note%d" % which, func() -> ArrayMesh:
		var s := Soft.new()
		var c: Color = [CORAL, TEAL, GOLD][which % 3]
		var tilt := Basis(Vector3.BACK, 0.35)
		s.ball(Vector3(-0.022, -0.030, 0), Vector3(0.026, 0.019, 0.014), c, tilt, 6)
		s.limb(Vector3(0.001, -0.026, 0), Vector3(0.001, 0.050, 0), 0.0055, 0.0055, c)
		if which % 2:
			s.ball(Vector3(0.050, -0.022, 0), Vector3(0.026, 0.019, 0.014), c, tilt, 6)
			s.limb(Vector3(0.073, -0.018, 0), Vector3(0.073, 0.058, 0), 0.0055, 0.0055, c)
			s.limb(Vector3(0.001, 0.050, 0), Vector3(0.073, 0.058, 0), 0.0105, 0.0105, c)
		else:
			s.drop(Vector3(0.036, 0.018, 0), Vector3(0.001, 0.052, 0), 0.012, 0.007, c)
		return s.commit())


# ------------------------------------------------------------------ somewhere to sit

static func chair_stand(s: Soft) -> void:
	s.add(Soft._turned("chair_foot", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.88), Vector2(0.35, 1.0), Vector2(0.8, 0.95), Vector2(1.0, 0.80), Vector2(1.0, 0.0)]), 26), Transform3D(Basis.from_scale(Vector3(0.56, 0.085, 0.56)), Vector3(0, 0, -0.10)), DARK.lightened(0.05))
	s.ring(Vector3(0, 0.075, -0.10), Vector2(0.49, 0.49), 0.022, HONEY, Basis.IDENTITY, 0.8)
	# One bent branch, up behind the basket and over it.
	var way: Array = [Vector3(0, 0.06, -0.50), Vector3(0, 0.42, -0.74), Vector3(0, 1.00, -0.845), Vector3(0, 1.58, -0.76), Vector3(0, 1.98, -0.54), Vector3(0, 2.185, -0.23), Vector3(0, 2.21, 0.02)]
	var smooth: Array = []
	var radii: Array = []
	for i in way.size() - 1:
		for k in 4:
			var t := k / 4.0
			smooth.append((way[i] as Vector3).cubic_interpolate(way[i + 1], way[maxi(i - 1, 0)], way[mini(i + 2, way.size() - 1)], t))
			radii.append(lerpf(0.062, 0.036, (i + t) / (way.size() - 1)))
	smooth.append(way[-1])
	radii.append(0.036)
	s.chain(smooth, radii, func(i: int) -> Color: return OAK.lightened(0.05) if i % 6 == 3 else OAK)
	s.ball(way[-1], Vector3.ONE * 0.050, HONEY, Basis.IDENTITY, 7)
	# A leaf still grows on it.
	s.drop(Vector3(0.13, 2.13, -0.44), Vector3(0.02, 2.06, -0.46), 0.052, 0.012, LEAF, false, Vector3.UP)
	s.drop(Vector3(-0.10, 2.20, -0.34), Vector3(-0.01, 2.13, -0.36), 0.042, 0.010, LEAF.lightened(0.12), false, Vector3.UP)


## How wide the shell is open in front, from near its top (0) to the bottom (1).
static func shell_open(down: float) -> float:
	return lerpf(1.10, 0.84, smoothstep(0.0, 0.45, down)) * sqrt(maxf(0.0, 1.0 - smoothstep(0.60, 0.82, down)))


## How far this point has to come forward until it's no longer in the shell's side or behind it.
static func short_of_shell(p: Vector3) -> float:
	var q := (p - SHELL_AT) / (SHELL - Vector3.ONE * 0.075)
	var y := clampf(q.y, -0.98, 0.98)
	var wide := sqrt(1.0 - y * y)                 # how big round it is at this height
	var edge := shell_open(acos(y) / PI) * PI * 0.60
	# Beside the shell nothing is in the way in front of its edge, and inside it goes back to the round wall.
	var back := cos(edge) * wide
	if absf(q.x) < sin(edge) * wide or edge < PI * 0.5:
		back = -sqrt(maxf(0.0, wide * wide - q.x * q.x))
	# Antlers and tall hats end over the rim, so they have to be in front of it all the way up.
	if q.y > 0.8 and q.x * q.x + q.y * q.y > 0.8:
		back = maxf(back, 0.06)
	return maxf(0.0, back - q.z) * SHELL.z


## Half a big nutshell on a rope, with cushions in it.
static func chair_basket(s: Soft) -> void:
	var middle := SHELL_AT
	var size := SHELL
	var up := 24
	var across := 29
	var rows: Array = []
	var inner: Array = []
	for i in up + 1:
		var tilt := lerpf(0.10, PI - 0.02, i / float(up))         # from near the top down to the bottom
		# Wide open in front, and it closes towards the bottom, where you sit.
		var down := i / float(up)
		var open := shell_open(down)
		var line: Array[Vector3] = []
		var deep: Array[Vector3] = []
		for j in across:
			var a := lerpf(open * PI * 0.60, TAU - open * PI * 0.60, j / float(across - 1))
			var d := Vector3(sin(a) * sin(tilt), cos(tilt), cos(a) * sin(tilt))
			var ridge := 0.012 * sin(j * 1.9) * sin(tilt)
			line.append(middle + d * (size + Vector3.ONE * ridge))
			deep.append(middle + d * (size - Vector3.ONE * 0.042))
		rows.append(line)
		inner.append(deep)
	var bark := Color("a8744e")
	s.sheet(rows, func(i: int, j: int) -> Color: return bark.lightened(0.10) if (i + j / 2) % 3 == 0 else (bark.darkened(0.07) if j % 4 == 1 else bark), middle, false, false)
	s.sheet(inner, func(i: int, _j: int) -> Color: return Color("f0cf9f") if i % 4 else Color("e8c290"), middle, false, true)
	# The edge of the shell, all the way round.
	var edge: Array = []
	var last := 0
	while last < up and rows[last][0].distance_to(rows[last][across - 1]) > 0.01:
		last += 1
	for i in last + 1:
		edge.append((rows[i][0] + inner[i][0]) * 0.5)
	for i in range(last, -1, -1):
		edge.append((rows[i][across - 1] + inner[i][across - 1]) * 0.5)
	for i in edge.size() - 1:
		if edge[i].distance_to(edge[i + 1]) > 0.004:
			s.limb(edge[i], edge[i + 1], 0.030, 0.030, HONEY, false, 8)
			s.ball(edge[i + 1], Vector3.ONE * 0.030, HONEY, Basis.IDENTITY, 4)
	s.limb(edge[0], edge[-1], 0.030, 0.030, HONEY, true, 8)
	# Rope to the branch, with a knot.
	s.limb(Vector3(0, SWING + 0.02, 0.0), Vector3(0, 2.03, 0.02), 0.017, 0.017, MILK)
	s.ball(Vector3(0, 2.055, 0.02), Vector3(0.050, 0.036, 0.050), MILK.darkened(0.06), Basis.IDENTITY, 6)
	pad(s, Vector3(0, 0.495, 0.02), Vector3(0.98, 0.19, 0.76), TEAL, Basis.IDENTITY, 0.86)
	pad(s, Vector3(-0.24, 0.83, -0.43), Vector3(0.54, 0.48, 0.20), CORAL, Basis(Vector3.RIGHT, -0.26) * Basis(Vector3.BACK, 0.10))
	pad(s, Vector3(0.28, 0.79, -0.42), Vector3(0.48, 0.42, 0.18), MILK, Basis(Vector3.RIGHT, -0.24) * Basis(Vector3.BACK, -0.14))


static func nest(s: Soft) -> void:
	pad(s, Vector3(0, 0.125, 0.03), Vector3(2.34, 0.25, 1.52), TEAL, Basis.IDENTITY, 0.80)
	pad(s, Vector3(0, 0.215, 0.10), Vector3(1.96, 0.16, 1.18), Color("8cc0b4"), Basis.IDENTITY, 0.82)
	# Pillows piled up round the back, no two alike.
	var tones := [LILAC, CORAL, MILK, GOLD, BLUSH, Color("7fb0cf")]
	for i in 6:
		var a := lerpf(-1.42, 1.42, i / 5.0)
		var at := Vector3(sin(a) * 0.95, 0.42 + 0.035 * (i % 2), -0.02 - cos(a) * 0.55)
		var lean := Basis(Vector3.UP, -a) * Basis(Vector3.RIGHT, -0.36) * Basis(Vector3.BACK, 0.13 * sin(i * 2.7))
		pad(s, at, Vector3(0.62, 0.48, 0.24), tones[i], lean)
		s.ball(at + lean * Vector3(0, 0.0, 0.112), Vector3(0.024, 0.024, 0.012), tones[i].darkened(0.22), lean, 5)
	for i in 2:
		var x := -0.36 if i == 0 else 0.42
		pad(s, Vector3(x, 0.72, -0.60), Vector3(0.52, 0.40, 0.22), [Color("7fb0cf"), LILAC][i].lightened(0.08), Basis(Vector3.RIGHT, -0.30) * Basis(Vector3.BACK, 0.16 - i * 0.30))
	# A blanket that slid over the edge and hangs down along it, and a starfish somebody left.
	var rows: Array = []
	for i in 13:
		var line: Array[Vector3] = []
		for j in 13:
			var u := j / 12.0 - 0.5
			var x := 0.60 + u * 0.56
			var rim := 0.03 + 0.79 * pow(1.0 - pow(x / 1.20, 2.6), 0.42)          # the edge of the mattress in front of `x`
			var fold := 0.010 * sin(u * 19.0) * smoothstep(3.0, 9.0, i)
			var at := Vector2(rim - 0.42 + 0.055 * i, 0.302) if i < 6 else (Vector2(rim - 0.10, 0.182) + Vector2(sin((i - 5) * PI / 8.0), cos((i - 5) * PI / 8.0)) * 0.120 if i < 9 else Vector2(rim + 0.022, 0.182 - 0.036 * (i - 9)))
			line.append(Vector3(x, at.y + 0.004 * sin(u * 14.0), at.x + fold))
		rows.append(line)
	s.sheet(rows, func(i: int, _j: int) -> Color: return MILK if i in [9, 10] else (BLUSH if i % 2 else BLUSH.lightened(0.12)), Vector3(0.60, -0.4, 0.1), false, true)
	s.star(Vector3(-0.02, 0.335, 0.34), 0.105, GOLD, Basis(Vector3.RIGHT, PI * 0.5) * Basis(Vector3.BACK, 0.4))


# ------------------------------------------------------------------ on a wall

static func clock(s: Soft) -> void:
	var at := Vector3(0, 0.40, 0)
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	# A flower of twelve round lobes, one for each hour.
	for i in 12:
		var a := TAU * i / 12.0
		s.ball(at + Vector3(sin(a) * 0.315, cos(a) * 0.315, -0.020), Vector3(0.082, 0.082, 0.046), CORAL if i % 2 else BLUSH, Basis.IDENTITY, 7)
	s.ball(at + Vector3(0, 0, -0.022), Vector3(0.315, 0.315, 0.040), OAK, Basis.IDENTITY, 9)
	s.ring(at + Vector3(0, 0, 0.022), Vector2(0.292, 0.292), 0.026, GOLD, flat, 1.0)
	s.add(_disc(), Transform3D(flat * Basis.from_scale(Vector3(0.284, 0.030, 0.284)), at + Vector3(0, 0, 0.004)), Color("d9eee6"))
	# Two hills of water at the bottom of the dial, for the fish to swim over.
	for side: float in [-1.0, 1.0]:
		s.ball(at + Vector3(side * 0.085, -0.135, 0.034), Vector3(0.120, 0.055, 0.004), Color("8fc7c4"), Basis.IDENTITY, 6)
	for i in 12:
		var a := TAU * i / 12.0
		var big := 0.020 if i % 3 == 0 else 0.012
		s.ball(at + Vector3(sin(a) * 0.236, cos(a) * 0.236, 0.036), Vector3(big, big, 0.010), GOLD if i % 3 == 0 else Color.WHITE, Basis.IDENTITY, 6)


## The hour hand is a small fish: its nose points at the hour.
static func clock_fish(s: Soft) -> void:
	var c := Color("f0884f")
	s.limb(Vector3(0, -0.03, 0), Vector3(0, 0.050, 0), 0.0080, 0.0080, DARK)
	s.ball(Vector3(0, 0.122, 0.006), Vector3(0.052, 0.074, 0.024), c, Basis.IDENTITY, 9)
	s.ball(Vector3(0, 0.150, 0.014), Vector3(0.036, 0.038, 0.021), Color("ffdcae"), Basis.IDENTITY, 7)
	for side: float in [-1.0, 1.0]:
		s.drop(Vector3(side * 0.050, 0.012, 0.004), Vector3(0, 0.066, 0.004), 0.028, 0.010, c.darkened(0.10))
		s.drop(Vector3(side * 0.078, 0.092, 0.004), Vector3(side * 0.036, 0.130, 0.004), 0.020, 0.009, c.lightened(0.14))
		s.ball(Vector3(side * 0.022, 0.160, 0.032), Vector3(0.0095, 0.0110, 0.005), INK, Basis.IDENTITY, 6)
		s.ball(Vector3(side * 0.022 + 0.003, 0.164, 0.037), Vector3(0.0032, 0.0036, 0.002), Color.WHITE, Basis.IDENTITY, 4)
	for y: float in [0.098, 0.076]:
		s.ball(Vector3(0, y, 0.026), Vector3(0.036 if y > 0.09 else 0.026, 0.0065, 0.005), Color("fff1d8"), Basis.IDENTITY, 5)


## And the long hand is a stem with a bubble at the end.
static func clock_bubble(s: Soft) -> void:
	s.limb(Vector3(0, -0.035, 0), Vector3(0, 0.185, 0), 0.0070, 0.0050, TEAL.darkened(0.25))
	s.ring(Vector3(0, 0.206, 0), Vector2(0.020, 0.020), 0.0062, TEAL.darkened(0.10), Basis(Vector3.RIGHT, PI * 0.5), 1.0)
	s.ball(Vector3(0, 0, 0.004), Vector3(0.019, 0.019, 0.012), GOLD, Basis.IDENTITY, 6)


## The wreath wears the season: blossom, shells, red leaves, or berries and snow.
static func wreath(season: int) -> ArrayMesh:
	return GiftThings.part("wreath%d" % season, func() -> ArrayMesh:
		var s := Soft.new()
		_wreath(s, season)
		return s.commit())


## A fat little leaf from few faces: there are many of them.
static func _leaf(s: Soft, foot: Vector3, tip: Vector3, wide: float, deep: float, c: Color) -> void:
	var along := tip - foot
	var side := along.cross(Vector3.BACK).normalized() * wide
	var up := side.cross(along).normalized() * deep
	var ring := [foot + along * 0.30 + side * 0.72, foot + along * 0.68 + side, foot + along * 0.68 - side, foot + along * 0.30 - side * 0.72]
	for front: float in [1.0, -1.0]:
		var ridge := [foot, foot + along * 0.55 + up * front, tip]
		for t: Array in [[ridge[0], ring[0], ridge[1]], [ring[0], ring[1], ridge[1]], [ring[1], ridge[2], ridge[1]], [ridge[2], ring[2], ridge[1]], [ring[2], ring[3], ridge[1]], [ring[3], ridge[0], ridge[1]]]:
			for i: int in ([0, 1, 2] if front < 0.0 else [0, 2, 1]):
				s.verts.append(t[i])
				s.norms.append(((t[i] as Vector3) - (foot + along * 0.5 - up * front * 1.6)).normalized().lerp(up.normalized() * front, 0.55).normalized())
				s.cols.append(c)


static func _wreath(s: Soft, season: int) -> void:
	var at := Vector3(0, 0.37, -0.055)           # its back lies on the wall
	var flat := Basis(Vector3.RIGHT, PI * 0.5)
	s.ring(at, Vector2(0.255, 0.255), 0.040, DARK.lightened(0.10), flat, 1.0)
	var greens: Array = [[Color("a5cf7f"), Color("86b867")], [Color("6da85a"), Color("4f8f58")], [Color("d9713f"), Color("e6a63f")], [Color("3f7f5c"), Color("5a9a72")]][season]
	var r := RandomNumberGenerator.new()
	r.seed = 90 + season
	for i in 72:
		var a := TAU * i / 72.0 + r.randf_range(-0.05, 0.05)
		var side: float = [-1.0, 0.0, 1.0][i % 3]
		var out := Vector3(sin(a), cos(a), 0)
		var along := Vector3(cos(a), -sin(a), 0)
		var foot := at + out * (0.255 + side * 0.022) + Vector3(0, 0, 0.012 * (i % 2))
		var tip := foot + along * r.randf_range(0.10, 0.135) + out * side * 0.070 + Vector3(0, 0, 0.034 + 0.032 * (1.0 - absf(side)))
		_leaf(s, foot, tip, 0.034 if season != 3 else 0.025, 0.014, (greens[i % 2] as Color).lerp(MILK, r.randf_range(0.0, 0.14)))
	for i in 9:
		var a := TAU * i / 9.0 + 0.25
		var spot := at + Vector3(sin(a) * 0.258, cos(a) * 0.258, 0.070)
		match season:
			Seasons.SPRING:
				s.flower(spot, 0.056 if i % 2 else 0.046, Color("fbd3dc") if i % 2 else Color("fffaf2"), GOLD, Basis(Vector3.UP, PI))
			Seasons.SUMMER:
				if i % 3 == 0:
					s.star(spot, 0.062, Color("f0a35f"), Basis(Vector3.UP, PI) * Basis(Vector3.BACK, i))
				elif i % 3 == 1:
					for k in 5:
						var b := (k - 2) * 0.42 + i
						s.drop(spot + Vector3(sin(b), cos(b), 0) * 0.046, spot - Vector3(sin(float(i)), cos(float(i)), 0) * 0.016, 0.017, 0.014, MILK if k % 2 else BLUSH, false, Vector3.BACK)
				else:
					s.ball(spot, Vector3(0.024, 0.024, 0.020), Color("fff6ee"), Basis.IDENTITY, 7)
			Seasons.AUTUMN:
				if i % 2:
					s.ball(spot, Vector3(0.030, 0.034, 0.028), Color("c98a4f"), Basis.IDENTITY, 7)
					s.ball(spot + Vector3(0, 0.020, 0.0), Vector3(0.033, 0.018, 0.031), Color("8a5a3c"), Basis.IDENTITY, 6)
				else:
					for k in 6:
						s.ball(spot + Vector3(cos(TAU * k / 6.0) * 0.019, 0, sin(TAU * k / 6.0) * 0.016), Vector3(0.018, 0.030, 0.018), Color("ee8a2c") if k % 2 else Color("e07a20"), Basis.IDENTITY, 5)
					s.limb(spot + Vector3(0, 0.026, 0), spot + Vector3(0.008, 0.046, 0), 0.006, 0.004, LEAF.darkened(0.2))
			_:
				for k in 3:
					s.ball(spot + Vector3(sin(TAU * k / 3.0 + i) * 0.022, cos(TAU * k / 3.0 + i) * 0.022, 0.002 * k), Vector3.ONE * 0.019, Color("d6463f"), Basis.IDENTITY, 6)
				if i % 2:
					s.ball(spot + Vector3(0.02, 0.036, -0.014), Vector3(0.050, 0.020, 0.030), Color("fbfdff"), Basis(Vector3.BACK, 0.4 - a), 6)
	s.bow(at + Vector3(0, -0.245, 0.092), 0.125, [Color("e58fa6"), Color("5fa3b8"), Color("b8573f"), Color("d6463f")][season], Basis(Vector3.UP, PI))


# ------------------------------------------------------------------ tea, and a ship in a bottle

static func tea_corner(s: Soft) -> void:
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var out := Vector3(cos(a), 0, sin(a))
		s.chain([out * 0.30 + Vector3.UP * 0.035, out * 0.235 + Vector3.UP * 0.22, out * 0.12 + Vector3.UP * 0.40, out * 0.16 + Vector3.UP * 0.565], [0.034, 0.030, 0.030, 0.034], func(_i: int) -> Color: return OAK)
		s.ball(out * 0.31 + Vector3.UP * 0.028, Vector3(0.044, 0.030, 0.044), DARK, Basis.IDENTITY, 6)
	s.ring(Vector3(0, 0.40, 0), Vector2(0.12, 0.12), 0.016, HONEY)
	s.add(Soft._turned("tea_top", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.90), Vector2(0.4, 1.0), Vector2(0.8, 0.985), Vector2(1.0, 0.93), Vector2(1.0, 0.0)]), 28), Transform3D(Basis.from_scale(Vector3(0.42, 0.062, 0.42)), Vector3(0, 0.560, 0)), OAK.lightened(0.05))
	s.add(_disc(), Transform3D(Basis.from_scale(Vector3(0.34, 0.010, 0.34)), Vector3(0, 0.618, 0)), Color("9cc9bd"))
	s.ring(Vector3(0, 0.627, 0), Vector2(0.335, 0.335), 0.011, MILK, Basis.IDENTITY, 0.8)
	# The burner: a brass ring on three legs over a little candle.
	for i in 3:
		var a := TAU * i / 3.0
		s.limb(Vector3(-0.07 + cos(a) * 0.115, 0.625, -0.06 + sin(a) * 0.115), Vector3(-0.07 + cos(a) * 0.105, 0.725, -0.06 + sin(a) * 0.105), 0.011, 0.011, GOLD)
	s.ring(Vector3(-0.07, 0.728, -0.06), Vector2(0.108, 0.108), 0.013, GOLD)
	s.ball(Vector3(-0.07, 0.648, -0.06), Vector3(0.044, 0.022, 0.044), MILK, Basis.IDENTITY, 6)
	kettle(s, Vector3(-0.07, 0.735, -0.06))
	for i in 2:
		cup(s, [Vector3(0.175, 0.628, 0.075), Vector3(0.02, 0.628, 0.205)][i], [CORAL, LILAC][i], i * 1.4 + 0.3)
	# A jar with leaves in it, and a biscuit for whoever comes by.
	s.add(Soft._turned("tea_jar", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.86), Vector2(0.12, 1.0), Vector2(0.72, 1.0), Vector2(0.86, 0.74), Vector2(1.0, 0.74), Vector2(1.0, 0.0)]), 18), Transform3D(Basis.from_scale(Vector3(0.056, 0.125, 0.056)), Vector3(0.215, 0.628, -0.135)), Color("bfe0d4"))
	s.ball(Vector3(0.215, 0.760, -0.135), Vector3(0.050, 0.022, 0.050), HONEY, Basis.IDENTITY, 6)
	for i in 3:
		s.drop(Vector3(0.215 + (i - 1) * 0.022, 0.722, -0.079), Vector3(0.215, 0.664, -0.077), 0.013, 0.005, LEAF.darkened(0.1 * i), false, Vector3.BACK)
	s.ball(Vector3(-0.225, 0.637, 0.135), Vector3(0.050, 0.012, 0.050), Color("e2b26c"), Basis.IDENTITY, 6)
	s.ball(Vector3(-0.205, 0.655, 0.120), Vector3(0.050, 0.012, 0.050), Color("eabf7c"), Basis(Vector3.BACK, 0.3), 6)


static func kettle(s: Soft, at: Vector3) -> void:
	var c := Color("5fa79c")
	s.add(Soft._turned("tea_kettle", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.62), Vector2(0.10, 0.90), Vector2(0.34, 1.0), Vector2(0.62, 0.86), Vector2(0.84, 0.56), Vector2(0.93, 0.36), Vector2(0.95, 0.0)]), 24), Transform3D(Basis.from_scale(Vector3(0.150, 0.205, 0.150)), at), c)
	s.ring(at + Vector3(0, 0.074, 0), Vector2(0.149, 0.149), 0.007, MILK)
	s.ball(at + Vector3(0, 0.196, 0), Vector3(0.062, 0.018, 0.062), c.darkened(0.12), Basis.IDENTITY, 6)
	s.ball(at + Vector3(0, 0.226, 0), Vector3(0.022, 0.020, 0.022), CORAL, Basis.IDENTITY, 6)
	s.chain([at + Vector3(0.115, 0.070, 0.045), at + Vector3(0.185, 0.115, 0.075), at + Vector3(0.222, 0.180, 0.090)], [0.032, 0.022, 0.017], func(_i: int) -> Color: return c.lightened(0.05))
	var bow: Array = []
	var thick: Array = []
	for i in 11:
		var a := PI * i / 10.0
		bow.append(at + Vector3(cos(a) * 0.118, 0.155 + sin(a) * 0.165, cos(a) * 0.045))
		thick.append(0.011 if i < 3 or i > 7 else 0.017)
	s.chain(bow, thick, func(i: int) -> Color: return HONEY if i in [3, 4, 5, 6] else GOLD)


static func cup(s: Soft, at: Vector3, c: Color, turn: float) -> void:
	s.add(Soft._turned("tea_cup", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.55), Vector2(0.14, 0.78), Vector2(0.55, 0.97), Vector2(1.0, 1.0), Vector2(1.0, 0.88), Vector2(0.78, 0.82), Vector2(0.76, 0.0)]), 18), Transform3D(Basis.from_scale(Vector3(0.050, 0.070, 0.050)), at), c)
	s.ball(at + Vector3(0, 0.0545, 0), Vector3(0.041, 0.003, 0.041), Color("c98f4a"), Basis.IDENTITY, 5)
	var out := Vector3(cos(turn), 0, sin(turn))
	s.ring(at + Vector3(0, 0.038, 0) + out * 0.052, Vector2(0.021, 0.021), 0.0065, c.darkened(0.08), Basis(out, Vector3(-out.z, 0, out.x), Vector3.DOWN), 1.0)


## A nutshell with a leaf for a sail, for the picture of the bottle in the menu.
static func little_boat(s: Soft) -> void:
	var at := Vector3(-0.03, SEA, 0)
	s.ball(at + Vector3(0, 0.012, 0), Vector3(0.085, 0.030, 0.040), HONEY.darkened(0.25), Basis.IDENTITY, 9)
	s.limb(at + Vector3(0, 0.02, 0), at + Vector3(0, 0.125, 0), 0.006, 0.005, OAK, true, 6)
	s.drop(at + Vector3(-0.058, 0.040, 0.004), at + Vector3(0.012, 0.128, 0.004), 0.040, 0.010, MILK, false, Vector3.BACK)



static func bottle_stand(s: Soft) -> void:
	for x: float in [-0.13, 0.13]:
		PresentLooks.round_box(s, Vector3(x, 0.0, 0), Vector3(0.062, 0.070, 0.22), 0.022, OAK)
		s.ball(Vector3(x, 0.066, 0.086), Vector3(0.032, 0.026, 0.028), HONEY, Basis.IDENTITY, 6)
		s.ball(Vector3(x, 0.066, -0.086), Vector3(0.032, 0.026, 0.028), HONEY, Basis.IDENTITY, 6)
	s.limb(Vector3(-0.13, 0.028, 0), Vector3(0.13, 0.028, 0), 0.018, 0.018, DARK)
	# The cork, with a ribbon at the neck.
	s.limb(Vector3(0.300, 0.168, 0), Vector3(0.352, 0.168, 0), 0.028, 0.032, Color("c99a6a"), true, 12)
	s.ring(Vector3(0.262, 0.168, 0), Vector2(0.040, 0.040), 0.009, CORAL, Basis(Vector3.BACK, PI * 0.5))
	# A little sea for it to sail on.
	var rows: Array = []
	for i in 7:
		var u := lerpf(-0.205, 0.165, i / 6.0)
		var wide := 0.100 * sqrt(maxf(0.0, 1.0 - pow(clampf((u + 0.02) / 0.205, -1.0, 1.0), 4.0)))
		var line: Array[Vector3] = []
		for j in 9:
			var v := j / 8.0 * 2.0 - 1.0
			line.append(Vector3(u, SEA + 0.006 * sin(u * 60.0 + v * 2.0) * (1.0 - v * v), v * maxf(wide, 0.004)))
		rows.append(line)
	s.sheet(rows, func(i: int, j: int) -> Color: return Color("6fb9c9") if (i + j) % 5 else Color("8fd0d8"), Vector3(0, 0, 0), false, true)
	var deep: Array = []
	for i in 6:
		var t := i / 5.0
		var line: Array[Vector3] = []
		for j in 24:
			var a := TAU * j / 24.0
			var q := Vector2(signf(cos(a)) * pow(absf(cos(a)), 0.7), sin(a)) * sqrt(maxf(0.0, 1.0 - t * t * 0.98))
			line.append(Vector3(-0.02 + q.x * 0.186, lerpf(SEA - 0.001, 0.053, t), q.y * 0.099))
		deep.append(line)
	s.sheet(deep, func(i: int, _j: int) -> Color: return Color("62b3c6").darkened(0.05 * i), Vector3(-0.02, SEA, 0), true, false)


static func bottle(s: Soft) -> void:
	var lie := Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(-0.245, 0.168, 0))
	s.add(Soft._turned("bottle", PackedVector2Array([Vector2(0.0, 0.0), Vector2(0.0, 0.055), Vector2(0.012, 0.090), Vector2(0.045, 0.116), Vector2(0.10, 0.122), Vector2(0.34, 0.122), Vector2(0.40, 0.108), Vector2(0.445, 0.072), Vector2(0.475, 0.040), Vector2(0.55, 0.034), Vector2(0.558, 0.040), Vector2(0.575, 0.040), Vector2(0.578, 0.030)]), 26), lie, Color.WHITE)
