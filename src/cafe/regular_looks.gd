class_name RegularLooks
## The small things regulars bring for themselves, and the mat that stays where they sit. On a
## table everything is laid out in the plate's own frame: +Z is away from the guest, +X to
## their left.

const MAT := 0.205
const PAPER := Color("fff6e2")
const STRAW := Color("d9ae6e")
const PATCH := {"minnow": Color("f3d9a0"), "oskar": Color("8fb6bd"), "gus": Color("c98c6b"), "rolo": Color("e7b2a4"), "juno": Color("b3a3cf"), "barnaby": Color("8d8a96")}


static func made(key: String, fill: Callable) -> ArrayMesh:
	return TokenLooks.made("regular_" + key, fill)


## A round woven mat, with a patch somebody sewed on it. The plate goes on top, so the patch
## shows when they aren't here.
static func mat(who: String) -> ArrayMesh:
	return made("mat_" + who, func(s: Soft) -> void:
		for i in 5:
			var r := MAT - 0.011 - i * 0.0225
			s.ring(Vector3(0, 0.0045, 0), Vector2(r, r), 0.0122, STRAW.darkened(0.10 * (i % 2)), Basis.IDENTITY, 0.42)
		for i in 16:
			var a := TAU * i / 16.0
			s.ball(Vector3(cos(a), 0, sin(a)) * (MAT + 0.004) + Vector3.UP * 0.004, Vector3(0.017, 0.0045, 0.012), STRAW.lightened(0.12), Basis(Vector3.UP, -a), 5)
		TokenLooks.disc(s, Vector3(0, 0.002, 0), 0.107, 0.0072, PATCH[who], 26)
		var stitches := 14
		for i in stitches:
			var a := TAU * i / stitches
			s.ball(Vector3(cos(a), 0, sin(a)) * 0.094 + Vector3.UP * 0.0095, Vector3(0.0085, 0.0018, 0.0026), PAPER, Basis(Vector3.UP, -a + PI * 0.5), 5)
		_sign(s, who))


## Lying flat, its foot toward whoever sits there.
static func _sign(s: Soft, who: String) -> void:
	var y := 0.0105
	var flat := Basis.IDENTITY
	match who:
		"minnow":
			s.ball(Vector3(0, y, 0.0), Vector3(0.040, 0.006, 0.052), PAPER, flat, 9)
			for d: Vector2 in [Vector2(-0.012, 0.016), Vector2(0.015, -0.004), Vector2(-0.006, -0.022), Vector2(0.008, 0.028)]:
				s.ball(Vector3(d.x, y + 0.0050, d.y), Vector3(0.0055, 0.002, 0.0055), Color("d9a06f"), flat, 5)
		"oskar":
			s.ball(Vector3(0, y, -0.008), Vector3(0.034, 0.006, 0.037), PAPER, flat, 9)
			s.ball(Vector3(0, y + 0.0012, 0.008), Vector3(0.0325, 0.006, 0.024), TokenLooks.RED, flat, 9)
			s.limb(Vector3(0, y, 0.026), Vector3(0, y, 0.066), 0.0048, 0.0036, TokenLooks.DARK, true, 7)
		"gus":
			s.ball(Vector3(0, y, 0.034), Vector3(0.025, 0.0055, 0.031), PAPER, flat, 8)
			s.limb(Vector3(0, y, 0.010), Vector3(0, y, -0.066), 0.0070, 0.0085, PAPER, true, 8)
		"rolo":
			s.ball(Vector3(0, y, -0.030), Vector3(0.056, 0.005, 0.013), PAPER, flat, 8)
			s.ball(Vector3(0, y + 0.001, -0.004), Vector3(0.036, 0.006, 0.030), TokenLooks.CUSTARD, flat, 9)
			s.ball(Vector3(0, y + 0.002, 0.016), Vector3(0.029, 0.006, 0.017), TokenLooks.CARAMEL, flat, 8)
			s.ball(Vector3(0, y + 0.003, 0.039), Vector3(0.012, 0.007, 0.012), Color("c93a48"), flat, 7)
		"juno":
			s.limb(Vector3(-0.036, y, -0.040), Vector3(0.022, y, 0.030), 0.0098, 0.0098, TokenLooks.YOLK, false, 7)
			s.limb(Vector3(0.022, y, 0.030), Vector3(0.036, y, 0.047), 0.0098, 0.0020, PAPER, true, 7)
			s.ball(Vector3(-0.039, y, -0.044), Vector3(0.011, 0.007, 0.011), Color("e58f8a"), flat, 6)
			for i in 5:
				s.ball(Vector3(0.006 + 0.011 * i, y - 0.001, -0.040 + 0.006 * sin(i * 1.7)), Vector3(0.0045, 0.002, 0.003), PAPER, flat, 5)
		"barnaby":
			for i in 3:
				s.ball(Vector3((i - 1) * 0.031, y, 0.0), Vector3(0.0145, 0.005, 0.050), PAPER, flat, 8)
			for x: float in [-0.0155, 0.0155]:
				s.ball(Vector3(x, y + 0.003, 0.018), Vector3(0.0092, 0.005, 0.031), TokenLooks.INK, flat, 7)


# ------------------------------------------------------------------ what they bring along

## What Oskar's float swims in. The glass and the float are the ones he gives away later.
static func glass_water(s: Soft) -> void:
	TokenLooks.rim(s)
	TokenLooks.turn(s, Vector3(0, 0.030, 0), [[0.0, 0.0001], [0.0, 0.066], [0.010, 0.074], [TokenLooks.WATER - 0.034, 0.077], [TokenLooks.WATER - 0.030, 0.0001]],
		func(i: int, _j: int) -> Color: return TokenLooks.SEA.lightened(0.30) if i == 3 else TokenLooks.SEA.darkened(0.04 * (3 - i)), 24)


## Two fat books, one across the other. The lower one is about drains.
static func books(s: Soft) -> void:
	for i in 2:
		var turn := Basis(Vector3.UP, 0.10 - 0.36 * i)
		var foot := Vector3(0.004 * i, 0.125 * i, 0)
		var c: Color = [Color("5f8f8a"), Color("d07a5e")][i]
		var big := Vector3(0.48, 0.125, 0.40) if i == 0 else Vector3(0.44, 0.115, 0.37)
		var one := Soft.new()
		PresentLooks.round_box(one, Vector3(0.006, 0.010, 0), Vector3(big.x - 0.026, big.y - 0.020, big.z - 0.026), 0.008, PAPER)
		PresentLooks.round_box(one, Vector3.ZERO, Vector3(big.x, 0.013, big.z), 0.006, c)
		PresentLooks.round_box(one, Vector3(0, big.y - 0.013, 0), Vector3(big.x, 0.013, big.z), 0.006, c)
		one.limb(Vector3(-big.x * 0.5 + 0.016, big.y * 0.5, -big.z * 0.5 + 0.03), Vector3(-big.x * 0.5 + 0.016, big.y * 0.5, big.z * 0.5 - 0.03), big.y * 0.5, big.y * 0.5, c, true, 10)
		for z: float in [-0.07, 0.07]:
			one.ring(Vector3(-big.x * 0.5 + 0.016, big.y * 0.5, z), Vector2(big.y * 0.5, big.y * 0.5), 0.0040, TokenLooks.BRASS, Basis(Vector3.RIGHT, PI * 0.5), 1.0)
		s.verts.append_array(Transform3D(turn, foot) * one.verts)
		s.norms.append_array(Transform3D(turn, Vector3.ZERO) * one.norms)
		s.cols.append_array(one.cols)


## Gus' spoon: long, wooden, with a string to hang it by. In the paw, bowl up.
static func spoon(s: Soft) -> void:
	s.limb(Vector3(0, -0.10, 0), Vector3(0, 0.26, 0), 0.017, 0.0125, TokenLooks.OAK, true, 9)
	s.ball(Vector3(0, 0.325, 0), Vector3(0.062, 0.082, 0.026), TokenLooks.OAK, Basis.IDENTITY, 10)
	s.ball(Vector3(0, 0.330, -0.014), Vector3(0.048, 0.066, 0.017), TokenLooks.OAK.darkened(0.16), Basis.IDENTITY, 9)
	s.ring(Vector3(0, -0.118, 0), Vector2(0.018, 0.018), 0.0045, TokenLooks.RED, Basis(Vector3.RIGHT, PI * 0.5), 1.0)
	s.ring(Vector3(0, -0.055, 0), Vector2(0.0165, 0.0165), 0.0052, TokenLooks.RED, Basis.IDENTITY, 1.0)


## Rolo's notebook, open, with a pencil in the fold.
static func notebook(s: Soft) -> void:
	PresentLooks.round_box(s, Vector3.ZERO, Vector3(0.250, 0.010, 0.170), 0.005, Color("9d4f4a"))
	for side: float in [-1.0, 1.0]:
		PresentLooks.round_box(s, Vector3(side * 0.059, 0.008, 0), Vector3(0.112, 0.013, 0.152), 0.006, PAPER)
		for i in 5:
			var wide := 0.036 - 0.010 * float(i == 4) - 0.004 * (i % 2)
			s.limb(Vector3(side * 0.059 + wide, 0.0212, 0.052 - i * 0.024), Vector3(side * 0.059 - wide, 0.0212, 0.052 - i * 0.024), 0.0022, 0.0022, Color("7b6b78"), true, 5)
	s.limb(Vector3(0.006, 0.026, -0.072), Vector3(-0.006, 0.026, 0.046), 0.0072, 0.0072, TokenLooks.YOLK, false, 7)
	s.limb(Vector3(-0.006, 0.026, 0.046), Vector3(-0.0085, 0.026, 0.068), 0.0072, 0.0014, PAPER, true, 7)


## Juno's sheet: the coast so far, and a lot of white.
static func sheet(s: Soft) -> void:
	PresentLooks.round_box(s, Vector3.ZERO, Vector3(0.40, 0.007, 0.29), 0.003, PAPER)
	var ink := Color("5d6f8c")
	var coast: Array = [Vector2(-0.17, 0.06), Vector2(-0.12, 0.09), Vector2(-0.07, 0.065), Vector2(-0.03, 0.10), Vector2(0.03, 0.085), Vector2(0.06, 0.03), Vector2(0.03, -0.01), Vector2(0.07, -0.05)]
	for i in coast.size() - 1:
		s.limb(Vector3(coast[i].x, 0.0085, coast[i].y), Vector3(coast[i + 1].x, 0.0085, coast[i + 1].y), 0.0032, 0.0032, ink, true, 6)
	for i in 3:
		s.ball(Vector3(-0.10 + 0.05 * i, 0.0075, 0.018 - 0.022 * (i % 2)), Vector3(0.020 - 0.004 * i, 0.0022, 0.013), Color("a9cf9a"), Basis.IDENTITY, 6)
	for i in 4:
		s.limb(Vector3(-0.16 + i * 0.03, 0.0082, -0.10), Vector3(-0.145 + i * 0.03, 0.0082, -0.10), 0.0022, 0.0022, ink, true, 5)


## In the paw, its point down and forward.
static func pencil(s: Soft) -> void:
	s.limb(Vector3(0, 0.12, 0.03), Vector3(0, -0.045, -0.015), 0.0125, 0.0125, TokenLooks.YOLK, false, 8)
	s.limb(Vector3(0, -0.045, -0.015), Vector3(0, -0.080, -0.0245), 0.0125, 0.0020, PAPER, true, 8)
	s.ball(Vector3(0, 0.125, 0.0315), Vector3.ONE * 0.0145, Color("e58f8a"), Basis.IDENTITY, 7)


## Barnaby's cardboard keyboard, laid along the edge of the table.
static func keyboard(s: Soft) -> void:
	PresentLooks.round_box(s, Vector3.ZERO, Vector3(0.60, 0.012, 0.165), 0.005, Color("c69565"))
	for i in 9:
		PresentLooks.round_box(s, Vector3(-0.248 + i * 0.062, 0.009, -0.004), Vector3(0.057, 0.008, 0.142), 0.004, PAPER)
	for i: int in [0, 1, 3, 4, 5, 7]:
		PresentLooks.round_box(s, Vector3(-0.217 + i * 0.062, 0.015, 0.026), Vector3(0.036, 0.008, 0.083), 0.004, TokenLooks.INK)


## The same, rolled up while there's food.
static func rolled(s: Soft) -> void:
	s.limb(Vector3(0, 0.032, -0.085), Vector3(0, 0.032, 0.085), 0.031, 0.031, Color("c69565"), false, 14)
	for z: float in [-1.0, 1.0]:
		s.ball(Vector3(0, 0.032, 0.085 * z), Vector3(0.031, 0.031, 0.004), PAPER, Basis.IDENTITY, 8)
		s.ball(Vector3(0, 0.032, 0.0875 * z), Vector3(0.013, 0.013, 0.004), Color("c69565").darkened(0.2), Basis.IDENTITY, 6)
	s.ring(Vector3(0, 0.032, 0.0), Vector2(0.032, 0.032), 0.0055, TokenLooks.RED, Basis(Vector3.RIGHT, PI * 0.5), 1.0)


## What grows and shrinks at a sleeper's nose.
static func snooze(s: Soft) -> void:
	s.ball(Vector3(0, 0, -0.055), Vector3(0.055, 0.052, 0.055), Color("dff4fb"), Basis.IDENTITY, 12)


static func snooze_shine(s: Soft) -> void:
	s.ball(Vector3(-0.020, 0.024, -0.090), Vector3(0.0075, 0.0095, 0.005), MeshKit.glow(Color.WHITE, 0.3), Basis.IDENTITY, 5)
