class_name PlayLooks
## The instruments, round and small. Each stands as it is held: the guitar's strings look to -Z and
## its neck goes to -X, the flute hangs down from its mouthpiece, the drum's leaf lies on y 0 and
## the rattle grows up out of the paw.

const NUT := Color("a8693d")
const NUT_DARK := Color("7d4a2b")
const FACE := Color("f0d9a6")
const REED := Color("c9c26a")
const REED_DARK := Color("9aa04c")
const BARK := Color("8a5f42")
const WOOD := Color("d9b27c")
const LEAF := Color("7fb069")
const LEAF_DARK := Color("5c8f4e")
const STRING := Color("fbf3df")
const CORAL := Color("ef8a72")
const TEAL := Color("5fb0a5")
const SHELL := Color("f7e3cf")

static var _kept := {}


static func instrument(item: String, big := 1.0) -> ArrayMesh:
	var key := "%s%.2f" % [item, big]
	if not _kept.has(key):
		var s := Soft.new()
		match item:
			PlayThings.GUITAR: _guitar(s)
			PlayThings.FLUTE: _flute(s)
			PlayThings.DRUM: _drum(s)
			PlayThings.RATTLE: _rattle(s)
		if big != 1.0:
			for i in s.verts.size():
				s.verts[i] *= big
		_kept[key] = s.commit()
	return _kept[key]


## Half a walnut with a lid of pale wood.
static func _guitar(s: Soft) -> void:
	# Only the back half: its open side is the lid.
	var half := PackedVector2Array()
	for i in 8:
		var a := PI * 0.5 * i / 7.0
		half.append(Vector2(sin(a), cos(a) if i < 7 else 0.0))
	s.add(Soft._turned("play_half", half, 24), Transform3D(Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(0.180, 0.100, 0.144)), Vector3(0, 0, -0.018)), NUT)
	# The furrows of the shell, and the ridge where its halves met.
	for i in 5:
		var x := -0.12 + 0.06 * i
		var high := 0.142 * sqrt(maxf(0.0, 1.0 - pow(x / 0.178, 2.0)))
		var way: Array = []
		for j in 7:
			var a := PI * (0.10 + 0.80 * j / 6.0)
			way.append(Vector3(x + 0.008 * sin(j * 2.1 + i), cos(a) * high, -0.018 + sin(a) * 0.102 * sqrt(maxf(0.05, 1.0 - pow(x / 0.178, 2.0)))))
		s.chain(way, [0.005, 0.009, 0.010, 0.010, 0.010, 0.009, 0.005], func(_n: int) -> Color: return NUT_DARK)
	s.ball(Vector3(0, 0, -0.022), Vector3(0.186, 0.150, 0.022), FACE, Basis.IDENTITY, 12)
	s.ring(Vector3(0, 0, -0.022), Vector2(0.182, 0.146), 0.011, NUT_DARK, Basis(Vector3.RIGHT, PI * 0.5))
	s.ball(Vector3(-0.012, 0, -0.040), Vector3(0.046, 0.046, 0.007), Color("4a2f28"), Basis.IDENTITY, 8)
	s.ring(Vector3(-0.012, 0, -0.043), Vector2(0.050, 0.050), 0.006, CORAL, Basis(Vector3.RIGHT, PI * 0.5))
	# A short neck, a round head with three pegs, and the bridge.
	s.limb(Vector3(-0.15, 0, -0.022), Vector3(-0.40, 0, -0.030), 0.031, 0.026, WOOD)
	s.ball(Vector3(-0.435, 0, -0.026), Vector3(0.056, 0.050, 0.022), NUT, Basis.IDENTITY, 8)
	for i in 3:
		s.limb(Vector3(-0.462 + 0.026 * i, 0.03, -0.022), Vector3(-0.466 + 0.028 * i, 0.070, -0.020), 0.006, 0.006, NUT_DARK, true, 6)
		s.ball(Vector3(-0.467 + 0.029 * i, 0.076, -0.020), Vector3(0.012, 0.012, 0.009), CORAL, Basis.IDENTITY, 5)
	s.limb(Vector3(0.098, -0.038, -0.046), Vector3(0.098, 0.038, -0.046), 0.010, 0.010, NUT_DARK)
	for i in 3:
		var y := -0.017 + 0.017 * i
		s.limb(Vector3(0.100, y * 1.25, -0.058), Vector3(-0.425, y * 0.8, -0.058), 0.0030, 0.0030, STRING, false, 5)
	for i in 3:
		s.limb(Vector3(-0.215 - 0.058 * i, -0.026, -0.050), Vector3(-0.215 - 0.058 * i, 0.026, -0.050), 0.0035, 0.0035, NUT_DARK, true, 5)
	# A small leaf tied to the neck.
	s.drop(Vector3(-0.452, -0.040, -0.022), Vector3(-0.480, -0.120, -0.030), 0.026, 0.008, LEAF)


## Two joints of reed with a leaf tied round it.
static func _flute(s: Soft) -> void:
	s.limb(Vector3(0, 0.012, 0), Vector3(0, -0.200, 0), 0.0300, 0.0330, REED)
	s.limb(Vector3(0, -0.200, 0), Vector3(0, -0.400, 0), 0.0330, 0.0310, REED.lerp(REED_DARK, 0.22))
	s.ring(Vector3(0, -0.201, 0), Vector2(0.034, 0.034), 0.007, REED_DARK)
	s.ring(Vector3(0, 0.006, 0), Vector2(0.029, 0.029), 0.007, WOOD)
	# It opens like a flower at the end.
	s.add(Soft._turned("play_bell", PackedVector2Array([Vector2(-0.056, 0.060), Vector2(-0.050, 0.066), Vector2(-0.034, 0.050), Vector2(-0.012, 0.036), Vector2(0.004, 0.031)]), 16), Transform3D(Basis.IDENTITY, Vector3(0, -0.402, 0)), REED)
	s.ball(Vector3(0, -0.450, 0), Vector3(0.056, 0.010, 0.056), Color("574a2c"), Basis.IDENTITY, 8)
	s.ring(Vector3(0, -0.455, 0), Vector2(0.062, 0.062), 0.0075, REED_DARK)
	for i in 5:
		s.ball(Vector3(0, -0.150 - 0.052 * i, -0.0315), Vector3(0.0100, 0.0100, 0.005), Color("574a2c"), Basis.IDENTITY, 6)
	s.ring(Vector3(0, -0.062, 0), Vector2(0.032, 0.032), 0.0080, CORAL)
	s.drop(Vector3(0.024, -0.060, 0.010), Vector3(0.105, -0.128, 0.026), 0.027, 0.007, LEAF, false, Vector3(0.5, 0.5, -1).normalized())
	s.drop(Vector3(0.024, -0.060, 0.010), Vector3(0.096, -0.022, 0.034), 0.022, 0.007, LEAF_DARK, false, Vector3(0.5, 0.5, -1).normalized())


## A bit of tree with a big leaf bound over it.
static func _drum(s: Soft) -> void:
	s.add(Soft._turned("play_stump", PackedVector2Array([Vector2(-0.215, 0.0), Vector2(-0.215, 0.128), Vector2(-0.196, 0.150), Vector2(-0.120, 0.150), Vector2(-0.050, 0.158), Vector2(-0.018, 0.164), Vector2(-0.004, 0.158), Vector2(0.0, 0.0)]), 26), Transform3D.IDENTITY, BARK)
	for i in 11:
		var a := TAU * i / 11.0 + 0.12 * sin(i * 3.0)
		var out := Vector3(cos(a), 0, sin(a))
		s.limb(out * 0.150 + Vector3.DOWN * (0.075 + 0.015 * (i % 3)), out * 0.146 + Vector3.DOWN * 0.190, 0.010, 0.013, BARK.darkened(0.12 + 0.05 * (i % 2)), true, 6)
	s.ball(Vector3(0.10, -0.150, -0.112), Vector3(0.030, 0.034, 0.018), WOOD, Basis(Vector3.UP, -0.73), 7)        # where a branch was
	s.ring(Vector3(0.10, -0.150, -0.114), Vector2(0.030, 0.034), 0.006, BARK.darkened(0.25), Basis(Vector3.UP, -0.73) * Basis(Vector3.RIGHT, PI * 0.5))
	# The leaf: a little dome with veins, its edge folded down in scallops.
	s.add(Soft._turned("play_leaf", PackedVector2Array([Vector2(-0.020, 0.176), Vector2(-0.006, 0.174), Vector2(0.004, 0.150), Vector2(0.011, 0.090), Vector2(0.014, 0.0)]), 26), Transform3D.IDENTITY, LEAF)
	for i in 13:
		var a := TAU * i / 13.0
		var out := Vector3(cos(a), 0, sin(a))
		s.drop(out * 0.166 + Vector3.DOWN * 0.004, out * 0.166 + Vector3.DOWN * (0.066 + 0.012 * (i % 2)), 0.044, 0.012, LEAF if i % 2 else LEAF.darkened(0.06), true, out)
	s.limb(Vector3(-0.150, 0.008, 0), Vector3(0.150, 0.008, 0), 0.0055, 0.0045, LEAF_DARK, true, 6)
	for i in 3:
		for side: float in [-1.0, 1.0]:
			var x := -0.075 + 0.070 * i
			s.limb(Vector3(x, 0.011, 0), Vector3(x + 0.050, 0.006, 0.090 * side), 0.0040, 0.0030, LEAF_DARK, true, 6)
	s.ring(Vector3(0, -0.036, 0), Vector2(0.170, 0.170), 0.0085, STRING.darkened(0.10))


## Small shells on a bent twig.
static func _rattle(s: Soft) -> void:
	s.limb(Vector3(0, -0.075, 0), Vector3(0, 0.105, 0), 0.022, 0.018, WOOD)
	s.limb(Vector3(0, -0.050, 0), Vector3(0, 0.035, 0), 0.026, 0.025, CORAL)
	s.ball(Vector3(0, -0.085, 0), Vector3(0.028, 0.022, 0.028), WOOD.darkened(0.12), Basis.IDENTITY, 7)
	var way: Array = []
	for i in 11:
		var a := -PI * 0.5 + TAU * i / 10.0
		way.append(Vector3(cos(a) * 0.105, 0.205 + sin(a) * 0.105, 0))
	s.chain(way, [0.012, 0.012, 0.012, 0.012, 0.012, 0.012, 0.012, 0.012, 0.012, 0.012, 0.012], func(_n: int) -> Color: return BARK)
	s.limb(Vector3(-0.098, 0.185, 0), Vector3(0.098, 0.185, 0), 0.0035, 0.0035, STRING, false, 6)
	s.limb(Vector3(-0.092, 0.245, 0), Vector3(0.092, 0.245, 0), 0.0035, 0.0035, STRING, false, 6)
	for i in 7:
		var row := i % 2
		var at := Vector3(-0.069 + 0.0235 * i, 0.238 if row else 0.178, 0.006 if row else -0.004)
		var c: Color = [SHELL, CORAL.lightened(0.35), Color("fff6e4"), TEAL.lightened(0.45)][i % 4]
		var turn := Basis(Vector3.BACK, 0.28 * sin(i * 2.3)) * Basis(Vector3.UP, 0.5 * sin(i * 1.7))
		s.drop(at + turn * Vector3(0, 0.020, 0), at + turn * Vector3(0, -0.050, 0), 0.034, 0.018, c, true, turn * Vector3.FORWARD)
		for j in 3:
			s.limb(at + turn * Vector3(0.0, 0.012, -0.013), at + turn * Vector3(-0.018 + 0.018 * j, -0.036, -0.013), 0.0025, 0.0035, c.darkened(0.16), true, 5)


# ------------------------------------------------------------------ the strap of the drum

## From both sides of the drum up over the shoulders. `rim` is where it's tied, `top` where it goes
## in under the chin, both on the right side; the left one is the same.
static func strap(rim: Vector3, top: Vector3, out: float) -> ArrayMesh:
	var s := Soft.new()
	for side: float in [-1.0, 1.0]:
		var way: Array = []
		var radii: Array = []
		for i in 8:
			var t := i / 7.0
			var p := rim.lerp(top, t) + Vector3(0.012, 0.0, -out) * sin(PI * t)
			way.append(Vector3(p.x * side, p.y, p.z))
			radii.append(0.0135)
		s.chain(way, radii, func(i: int) -> Color: return CORAL if i % 2 else SHELL)
		s.ball(Vector3(rim.x * side, rim.y, rim.z), Vector3.ONE * 0.022, WOOD, Basis.IDENTITY, 6)
	return s.commit()


## A note, white: every one gets its own colour.
static func note() -> ArrayMesh:
	if not _kept.has("note"):
		var s := Soft.new()
		var c := MeshKit.glow(Color.WHITE, 0.18)
		var tilt := Basis(Vector3.BACK, 0.35)
		s.ball(Vector3(-0.020, -0.045, 0), Vector3(0.036, 0.026, 0.018), c, tilt, 6)
		s.limb(Vector3(0.011, -0.038, 0), Vector3(0.011, 0.070, 0), 0.0075, 0.0075, c)
		s.drop(Vector3(0.056, 0.022, 0), Vector3(0.010, 0.074, 0), 0.017, 0.010, c)
		_kept["note"] = s.commit()
	return _kept["note"]


## Fish that come to listen. White belly, their colour comes with each.
static func little_fish() -> ArrayMesh:
	if not _kept.has("fish"):
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(0.050, 0.060, 0.105), Color.WHITE, Basis.IDENTITY, 8)
		for side: float in [-1.0, 1.0]:
			s.drop(Vector3(0, 0, 0.085), Vector3(0, 0.055 * side, 0.170), 0.012, 0.036, Color(0.92, 0.92, 0.92), false, Vector3.RIGHT)
			s.ball(Vector3(0.036 * side, 0.016, -0.068), Vector3(0.012, 0.015, 0.012), Color(0.13, 0.10, 0.16), Basis.IDENTITY, 5)
			s.drop(Vector3(0.040 * side, -0.010, -0.010), Vector3(0.085 * side, -0.030, 0.030), 0.020, 0.008, Color(0.9, 0.9, 0.9), true, Vector3.UP)
		s.drop(Vector3(0, 0.045, -0.02), Vector3(0, 0.092, 0.045), 0.012, 0.035, Color(0.92, 0.92, 0.92), true, Vector3.RIGHT)
		_kept["fish"] = s.commit()
	return _kept["fish"]


static func coin() -> ArrayMesh:
	if not _kept.has("coin"):
		var s := Soft.new()
		var gold := MeshKit.glow(Color("ffcf57"), 0.10)
		s.ball(Vector3.ZERO, Vector3(0.075, 0.075, 0.016), gold, Basis.IDENTITY, 9)
		s.ring(Vector3.ZERO, Vector2(0.070, 0.070), 0.010, Color("e8a63a"), Basis(Vector3.RIGHT, PI * 0.5))
		for side: float in [-1.0, 1.0]:
			s.star(Vector3(0, 0, 0.013 * side), 0.036, Color("fff0b8"), Basis.IDENTITY if side < 0.0 else Basis(Vector3.UP, PI))
		_kept["coin"] = s.commit()
	return _kept["coin"]
