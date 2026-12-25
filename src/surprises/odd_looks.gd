class_name OddLooks
## What the surprises look like, all of it round and soft. Every shape is made once and kept.
## shapes() lists them for tests/facing.gd.

const WOOD := Color("b98a5c")
const PALE := Color("e3bf90")
const DARK := Color("7d5638")
const ROPE := Color("e2cb9c")
const CREAM := Color("fdf3dc")
const RED := Color("d9604f")
const BLUE := Color("6f9fc4")
const TEAL := Color("5aa7a0")
const MUSTARD := Color("e9b94f")
const PLUM := Color("8a7099")
const GREEN := Color("8fb465")
const PINK := Color("f0a9ac")
const INK := Color("2f2a38")
const BRASS := Color("dba84f")
const SHELL := Color("f7e3c4")
const BEAK := Color("f5a53c")
const WHITE := Color("fbf8f2")
const GREY := Color("aeb9c5")

static var _kept := {}


static func made(key: String, fill: Callable) -> ArrayMesh:
	if not _kept.has(key):
		var s := Soft.new()
		fill.call(s)
		_kept[key] = s.commit()
	return _kept[key]


static func shapes() -> Dictionary:
	var out := {"raft": raft(), "raft quilt": quilt(), "raft egg": egg(), "raft egg shells": egg_shells(), "raft spoon": spoon(), "sock flag": sock()}
	for fat: int in 3:
		out["gull %d" % fat] = gull(fat)
	out["gull wing"] = gull_wing()
	out["cup of tea"] = cup()
	return out


static func shine() -> Color:
	return MeshKit.glow(Color.WHITE, 0.3)


## Two round eyes with a light in them, on something that looks along -Z.
static func eyes(s: Soft, at: Vector3, apart: float, r: float, turn := 0.5) -> void:
	for side: float in [-1.0, 1.0]:
		var out := Basis(Vector3.UP, -turn * side)
		var mid := at + Vector3(apart * side, 0, 0)
		s.ball(mid, Vector3(r, r * 1.12, r * 0.55), INK, out, 8)
		s.ball(mid + out * Vector3(r * 0.30, r * 0.42, -r * 0.42), Vector3.ONE * r * 0.30, shine(), Basis.IDENTITY, 5)


## A cup of tea to hold, its handle to the side.
static func cup() -> ArrayMesh:
	return made("cup of tea", func(s: Soft) -> void:
		TokenLooks.turn(s, Vector3.ZERO, [[0.0, 0.0], [0.0, 0.034], [0.012, 0.044], [0.060, 0.058], [0.088, 0.060], [0.086, 0.052], [0.070, 0.050], [0.069, 0.0]], func(i: int, _j: int) -> Color: return Color("9c6238") if i > 5 else (CREAM if i != 3 else BLUE), 20)
		s.arc(Transform3D(Basis.IDENTITY, Vector3(0.058, 0.045, 0)), Vector2(0.026, 0.026), -PI * 0.5, PI * 0.5, 0.007, CREAM, 6))


# ------------------------------------------------------------------ gulls

## A gull with short legs, looking along -Z, its feet on the ground. fat: 0 as usual, 1 has had
## lunch, 2 can't get off the ground any more.
static func gull(fat := 0) -> ArrayMesh:
	return made("gull%d" % fat, func(s: Soft) -> void:
		var big: float = [1.0, 1.30, 1.72][fat]
		var up: float = [0.215, 0.235, 0.265][fat]
		var round_ := Vector3(0.135 * big, 0.125 * lerpf(1.0, big, 0.75), 0.185 * lerpf(1.0, big, 0.5))
		s.ball(Vector3(0, up, 0.02), round_, WHITE, Basis(Vector3.RIGHT, 0.12), 11)
		for side: float in [-1.0, 1.0]:
			# Wings folded, or stuck out a little when there's no room beside the belly.
			var out := Basis(Vector3.UP, side * [0.0, 0.14, 0.30][fat]) * Basis(Vector3.BACK, side * [0.10, 0.30, 0.62][fat])
			s.ball(Vector3(round_.x * 0.86 * side, up + 0.025 + 0.02 * fat, 0.055), Vector3(0.036, 0.078, 0.165), GREY, out, 8)
			s.ball(Vector3(round_.x * 0.86 * side, up + 0.02, 0.055) + out * Vector3(0, 0, 0.145), Vector3(0.022, 0.032, 0.060), INK.lightened(0.25), out, 6)
			s.limb(Vector3(0.055 * side * big, up - round_.y * 0.7, 0.01), Vector3(0.058 * side * big, 0.018, 0.0), 0.013, 0.012, BEAK, false, 7)
			for toe: float in [-0.45, 0.0, 0.45]:
				s.drop(Vector3(0.058 * side * big, 0.012, 0.008), Vector3(0.058 * side * big, 0.010, 0.0) + Vector3(sin(toe) * 0.062, 0, -cos(toe) * 0.062), 0.014, 0.008, BEAK, true, Vector3.UP)
		s.ball(Vector3(0, up + 0.01, round_.z * 0.98), Vector3(0.060, 0.026, 0.085), WHITE, Basis(Vector3.RIGHT, 0.2), 7)
		var head := Vector3(0, up + round_.y * 0.80 + 0.075, -0.085 - 0.02 * fat)
		s.ball(head, Vector3(0.100, 0.100, 0.102), WHITE, Basis.IDENTITY, 10)
		if fat > 0:
			for side: float in [-1.0, 1.0]:
				s.ball(head + Vector3(0.062 * side, -0.036, -0.052), Vector3(0.042, 0.034, 0.036), PINK.lightened(0.35), Basis.IDENTITY, 7)
		eyes(s, head + Vector3(0, 0.018, -0.079), 0.050, 0.0185, 0.62)
		s.drop(head + Vector3(0, -0.014, -0.082), head + Vector3(0, -0.030, -0.182), 0.030, 0.024, BEAK, true, Vector3.UP)
		s.ball(head + Vector3(0, -0.038, -0.140), Vector3(0.012, 0.007, 0.014), RED, Basis.IDENTITY, 5))


## One wing spread out to the right, its root at the origin.
static func gull_wing() -> ArrayMesh:
	return made("gull wing", func(s: Soft) -> void:
		s.ball(Vector3(0.13, 0, 0), Vector3(0.17, 0.020, 0.072), GREY, Basis(Vector3.UP, -0.10), 8)
		s.ball(Vector3(0.34, 0.004, 0.035), Vector3(0.15, 0.014, 0.050), GREY, Basis(Vector3.UP, -0.34), 8)
		s.ball(Vector3(0.455, 0.004, 0.080), Vector3(0.062, 0.010, 0.027), INK.lightened(0.25), Basis(Vector3.UP, -0.45), 6))


# ------------------------------------------------------------------ the raft with the egg

const DECK := 0.32
const BED := Vector3(-0.72, DECK, -0.66)
const TABLE := Vector3(0.95, DECK, 0.42)
const TOP := 0.60
const EGG := Vector3(0.95, DECK + TOP + 0.02, 0.56)
const HIS := Vector3(0.28, DECK, 0.42)
const YOURS := Vector3(1.60, DECK, 0.42)
const POLE := Vector3(1.72, DECK, -1.18)


static func raft() -> ArrayMesh:
	return made("raft", func(s: Soft) -> void:
		for i in 8:
			var z := -1.26 + 0.36 * i
			var from := -1.95 + 0.11 * sin(i * 2.3)
			var to := 1.95 + 0.10 * sin(i * 3.7 + 1.0)
			var tone := WOOD.lerp(PALE, 0.22 * (i % 3)).darkened(0.05 * (i % 2))
			s.limb(Vector3(from, 0.12, z), Vector3(to, 0.12, z), 0.195, 0.195, tone, false, 14)
			for end: float in [from, to]:
				s.ball(Vector3(end, 0.12, z), Vector3(0.055, 0.195, 0.195), PALE, Basis.IDENTITY, 9)
				s.ring(Vector3(end + 0.052 * signf(end), 0.12, z), Vector2(0.095, 0.095), 0.011, WOOD, Basis(Vector3.BACK, PI * 0.5))
		for x: float in [-1.45, 1.36]:
			# Rope over every log and down between them.
			var points: Array = []
			var radii: Array = []
			for i in 49:
				var z := -1.47 + 2.94 * i / 48.0
				var on := fposmod(z + 1.26 + 0.18, 0.36) - 0.18
				points.append(Vector3(x + 0.012 * sin(i * 1.3), 0.12 + maxf(sqrt(maxf(0.0, 0.215 * 0.215 - on * on)), 0.150), z))
				radii.append(0.026)
			s.chain(points, radii, func(i: int) -> Color: return ROPE.darkened(0.06 * (i % 2)))
		_bed(s)
		_table(s)
		for at: Vector3 in [HIS, YOURS]:
			TokenLooks.turn(s, at, [[0.0, 0.0], [0.0, 0.150], [0.03, 0.165], [0.27, 0.150], [0.31, 0.175], [0.345, 0.170], [0.36, 0.13], [0.36, 0.0]], func(i: int, _j: int) -> Color: return DARK.lightened(0.15) if i < 3 else PALE)
		# A pole with a lamp, and a sock for a flag.
		s.limb(POLE, POLE + Vector3(0, 1.72, 0), 0.038, 0.030, DARK, true, 10)
		s.limb(POLE + Vector3(0, 1.42, 0), POLE + Vector3(-0.30, 1.50, 0), 0.020, 0.016, DARK, true, 8)
		s.limb(POLE + Vector3(-0.29, 1.50, 0), POLE + Vector3(-0.29, 1.40, 0), 0.008, 0.008, ROPE, true, 6)
		var lamp := POLE + Vector3(-0.29, 1.26, 0)
		s.ball(lamp, Vector3(0.082, 0.100, 0.082), MeshKit.glow(Color("ffd890"), 0.55), Basis.IDENTITY, 9)
		s.ball(lamp + Vector3(0, 0.095, 0), Vector3(0.062, 0.030, 0.062), BRASS, Basis.IDENTITY, 7)
		s.ball(lamp - Vector3(0, 0.095, 0), Vector3(0.056, 0.026, 0.056), BRASS, Basis.IDENTITY, 7))


static func _bed(s: Soft) -> void:
	for x: float in [-0.84, 0.86]:
		for z: float in [-0.34, 0.34]:
			s.ball(BED + Vector3(x, 0.05, z), Vector3(0.075, 0.075, 0.075), DARK, Basis.IDENTITY, 7)
	DawnBoatModel.slab(s, BED + Vector3(0, 0.13, 0), Vector3(1.86, 0.10, 0.90), WOOD)
	DawnBoatModel.slab(s, BED + Vector3(0, 0.25, 0), Vector3(1.78, 0.19, 0.84), CREAM)
	for i in 6:
		s.ball(BED + Vector3(-0.74 + 0.30 * i, 0.25, 0.425), Vector3(0.022, 0.022, 0.012), BLUE, Basis.IDENTITY, 5)
	# The head of the bed: a round board with a moon cut out in brass.
	s.ball(BED + Vector3(-0.95, 0.34, 0), Vector3(0.055, 0.42, 0.47), WOOD, Basis.IDENTITY, 12)
	s.ball(BED + Vector3(-0.905, 0.60, 0), Vector3(0.022, 0.065, 0.065), BRASS, Basis.IDENTITY, 8)
	s.ball(BED + Vector3(0.95, 0.20, 0), Vector3(0.050, 0.25, 0.46), WOOD, Basis.IDENTITY, 11)
	s.ball(BED + Vector3(-0.66, 0.39, 0), Vector3(0.20, 0.080, 0.33), WHITE, Basis(Vector3.BACK, 0.22), 9)


static func _table(s: Soft) -> void:
	TokenLooks.turn(s, TABLE, [[0.0, 0.0], [0.0, 0.20], [0.035, 0.19], [0.07, 0.06], [0.30, 0.045], [TOP - 0.06, 0.06], [TOP - 0.03, 0.10]], func(_i: int, _j: int) -> Color: return DARK.lightened(0.08))
	# A cloth with a scalloped edge.
	var wave := func(a: float, p: Array) -> float: return (0.020 * sin(a * 9.0)) if float(p[0]) < TOP - 0.05 else 0.0
	TokenLooks.turn(s, TABLE, [[TOP - 0.185, 0.425], [TOP - 0.180, 0.445], [TOP - 0.13, 0.440], [TOP - 0.03, 0.418], [TOP, 0.395], [TOP + 0.004, 0.0]], func(i: int, _j: int) -> Color: return RED if i < 2 else CREAM, 36, wave)
	for i in 14:
		var a := TAU * i / 14.0
		s.ball(TABLE + Vector3(cos(a) * 0.32, TOP + 0.002, sin(a) * 0.32), Vector3(0.030, 0.004, 0.030), RED.lightened(0.25), Basis.IDENTITY, 6)
	# A pot of tea and one cup.
	var pot := TABLE + Vector3(-0.10, TOP + 0.075, -0.15)
	s.ball(pot, Vector3(0.105, 0.082, 0.105), TEAL, Basis.IDENTITY, 10)
	s.ball(pot + Vector3(0, 0.080, 0), Vector3(0.056, 0.016, 0.056), TEAL.lightened(0.2), Basis.IDENTITY, 7)
	s.ball(pot + Vector3(0, 0.106, 0), Vector3.ONE * 0.019, CREAM, Basis.IDENTITY, 6)
	s.chain([pot + Vector3(0.08, -0.01, 0.0), pot + Vector3(0.145, 0.02, 0.0), pot + Vector3(0.175, 0.075, 0.0)], [0.030, 0.020, 0.015], func(_i: int) -> Color: return TEAL)
	s.arc(Transform3D(Basis.IDENTITY, pot + Vector3(-0.10, 0.004, 0)), Vector2(0.052, 0.052), PI * 0.5, PI * 1.5, 0.012, TEAL.darkened(0.1), 7)


## With an egg in it, on its own so it can be eaten.
static func egg() -> ArrayMesh:
	return made("egg", func(s: Soft) -> void:
		_cup(s, 1.0)
		s.ball(Vector3(0, 0.125, 0), Vector3(0.049, 0.064, 0.049), Color("e8b98d"), Basis.IDENTITY, 10)
		for i in 5:
			s.ball(Vector3(sin(i * 2.4) * 0.036, 0.142 + 0.008 * (i % 3), cos(i * 2.4) * 0.036), Vector3.ONE * 0.005, Color("b98660"), Basis.IDENTITY, 4))


static func _cup(s: Soft, big: float) -> void:
	TokenLooks.turn(s, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * big), Vector3.ZERO), [[0.0, 0.0], [0.0, 0.046], [0.012, 0.047], [0.026, 0.020], [0.042, 0.018], [0.066, 0.044], [0.104, 0.056], [0.109, 0.053], [0.100, 0.044], [0.080, 0.030], [0.076, 0.0]], func(i: int, _j: int) -> Color: return MUSTARD if i in [4, 5] else CREAM, 22)


## What's left when somebody has eaten it.
static func egg_shells() -> ArrayMesh:
	return made("egg shells", func(s: Soft) -> void:
		_cup(s, 1.0)
		for i in 4:
			s.ball(Vector3(0.085 + 0.035 * sin(i * 2.0), 0.010, 0.03 * cos(i * 2.6)), Vector3(0.020, 0.009, 0.016), Color("e8b98d"), Basis(Vector3.UP, i * 1.3), 6)
		s.ball(Vector3(0, 0.094, 0), Vector3(0.040, 0.018, 0.040), Color("f6c04c"), Basis.IDENTITY, 7))


static func spoon() -> ArrayMesh:
	return made("spoon", func(s: Soft) -> void:
		s.limb(Vector3(0, 0.010, 0.02), Vector3(0, 0.012, 0.13), 0.0065, 0.0085, Color("cfd6de"), true, 7)
		s.ball(Vector3(0, 0.011, -0.010), Vector3(0.022, 0.008, 0.032), Color("dfe5ea"), Basis.IDENTITY, 7))


## A striped sock that hangs from a pole by its cuff, blowing along +X.
static func sock() -> ArrayMesh:
	return made("sock", func(s: Soft) -> void:
		var points: Array = [Vector3(0, 0, 0), Vector3(0.09, -0.015, 0), Vector3(0.18, -0.035, 0), Vector3(0.27, -0.06, 0), Vector3(0.35, -0.09, 0), Vector3(0.385, -0.15, 0), Vector3(0.36, -0.225, 0)]
		s.chain(points, [0.062, 0.064, 0.063, 0.062, 0.066, 0.064, 0.050], func(i: int) -> Color: return RED if i % 2 == 0 else CREAM))


const PATCHES := ["d9604f", "f2d28b", "6f9fc4", "fdf3dc", "8fb465", "f0a9ac", "8a7099"]


## The patchwork over somebody who sleeps on their back, from the chest to over the feet. It lies on
## the bed, x 0 is its middle.
static func quilt() -> ArrayMesh:
	return made("quilt", func(s: Soft) -> void:
		var rows: Array = []
		const ALONG := 24
		const ACROSS := 22
		for i in ALONG + 1:
			var u := float(i) / ALONG
			var line: Array[Vector3] = []
			for j in ACROSS + 1:
				var v := float(j) / ACROSS * 2.0 - 1.0
				# A round belly, then two feet.
				var belly := 0.57 * exp(-pow((u - 0.30) / 0.30, 2.0)) + 0.10
				var feet := 0.32 * exp(-pow((u - 0.60) / 0.15, 2.0)) * (0.65 + 0.45 * exp(-pow((absf(v) - 0.24) / 0.20, 2.0)))
				var over := (belly + feet) * pow(maxf(0.0, 1.0 - pow(absf(v) * 1.02, 2.8)), 0.55)
				var y := over if absf(v) < 0.96 else 0.0
				y -= 0.17 * smoothstep(0.92, 1.0, absf(v))
				line.append(Vector3(lerpf(-0.27, 0.86, u), 0.345 + y + 0.006 * sin(u * 31.0) * sin(v * 17.0), v * 0.475))
			rows.append(line)
		s.sheet(rows, func(i: int, j: int) -> Color:
			var a := i / 4
			var b := j / 4
			var c := Color(PATCHES[(a * 3 + b * 5 + a * b) % PATCHES.size()])
			return c.darkened(0.12) if i % 4 == 0 or j % 4 == 0 else c, Vector3(0.2, 0.1, 0), false, true))


## A soft cap with a bobble for somebody's night, on their own head.
static func nightcap(c: Critter, tone: Color) -> MeshInstance3D:
	var k := Soft.new()
	Critter.cap(k, c.fig, func(_yaw: float) -> float: return 0.62, 0.035, tone, 5, 24, true)
	for i in 14:
		k.ball(c.fig.head_at(wrapf(TAU * i / 14.0, -PI, PI), 0.62, 0.045), Vector3.ONE * 0.052, CREAM, Basis.IDENTITY, 6)
	k.chain([Vector3(0, 0.70, 0.02), Vector3(0.10, 0.80, 0.08), Vector3(0.24, 0.79, 0.16), Vector3(0.34, 0.69, 0.22)], [0.17, 0.125, 0.085, 0.05], func(_i: int) -> Color: return tone)
	k.ball(Vector3(0.37, 0.64, 0.24), Vector3.ONE * 0.075, CREAM, Basis.IDENTITY, 7)
	return Surprise.mesh(c.head, k.commit())
