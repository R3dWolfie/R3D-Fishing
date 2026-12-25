class_name LegendLooks
## How the six old ones look, the hats of one of them, and what they leave behind to wear.
## Like all fish they are 1 long with the nose toward -Z.

const HATS := 6
static var _made := {}


static func shape(k: FishKit, s: Dictionary) -> void:
	var top: Color = s.top
	var belly: Color = s.belly
	var fin: Color = s.fin
	match str(s.legend):
		"mother": _mother(k, top, belly, fin)
		"thief": _thief(k, top, belly, fin)
		"sunday": _sunday(k, top, belly, fin)
		"mayor": _mayor(k, top, belly, fin)
		"kettle": _kettle(k, top, belly, fin)
		_:
			# There is nothing to see. A speck keeps the mesh from being empty.
			k.lump(Vector3.ZERO, Vector3.ONE * 0.002, belly, Color(0, 0, 0, 0), Basis.IDENTITY, 4)


## A sprat like the others, only she has been at it for sixty years: glasses, eyebrows, barnacles
## that came to stay, and three hooks somebody never got back.
static func _mother(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	BayFish._sprat(k, top, belly, fin)
	var r := FishMesh.smooth([[-0.49, 0.035, 0.03, 0.005], [-0.43, 0.1, 0.075, 0.0], [-0.27, 0.165, 0.112, -0.005], [-0.04, 0.165, 0.105, -0.008], [0.16, 0.09, 0.055, 0.0], [0.29, 0.042, 0.024, 0.0], [0.35, 0.036, 0.014, 0.0]], 3)
	var brass := Color("e2b04e")
	var white := Color("f6f3ea")
	for s: float in [-1.0, 1.0]:
		var out := Vector3(s, 0.12, -0.42).normalized()
		var eye := Vector3(0.062 * s, 0.03, -0.365) + out * 0.050
		var u := out.cross(Vector3.UP).normalized()
		var w := u.cross(out).normalized()
		var rim: Array = []
		var thick: Array = []
		for i in 17:
			var a := TAU * i / 16.0
			rim.append(eye + (u * cos(a) + w * sin(a)) * 0.072)
			thick.append(0.0075)
		k.tube(rim, thick, brass, 6)
		# The arm of the glasses goes back to where an ear would be.
		var back: Array = []
		for i in 5:
			back.append(FishMesh.on_skin(r, lerpf(-0.31, -0.19, i / 4.0), 0.28 - 0.05 * i, 0.008) * Vector3(s, 1, 1))
		k.tube(back, [0.006, 0.006, 0.006, 0.006, 0.004], brass, 5)
		k.tube([eye + w * 0.092 + u * s * 0.045, eye + w * 0.112, eye + w * 0.094 - u * s * 0.05], [0.010, 0.017, 0.008], white, 7)
	k.tube([Vector3(-0.034, 0.055, -0.452), Vector3(0, 0.070, -0.468), Vector3(0.034, 0.055, -0.452)], [0.007, 0.007, 0.007], brass, 6)
	for i in 9:
		var z := -0.16 + 0.043 * i
		var a := PI / 2 + 0.75 * sin(i * 2.4)
		var at := FishMesh.on_skin(r, z, absf(a) if a < PI / 2 else PI - a, 0.0)
		at.x *= 1.0 if a < PI / 2 else -1.0
		var big := 0.011 + 0.007 * absf(sin(i * 1.7))
		var up := Vector3(at.x, at.y, 0).normalized()
		k.tube([at - up * 0.004, at + up * big * 1.3], [big, big * 0.62], Color("d9d2c0"), 7, Color("b4a893"))
		k.lump(at + up * big * 1.35, Vector3.ONE * big * 0.42, Color("5c5348"), Color(0, 0, 0, 0), Basis.IDENTITY, 5)
	for i in 3:
		# Old hooks, worn like earrings.
		var from := Vector3(-0.030 - 0.004 * i, -0.036 - 0.010 * i, -0.470 + 0.026 * i)
		k.tube([from, from + Vector3(-0.022, -0.020, 0), from + Vector3(-0.026, -0.048, 0.002), from + Vector3(-0.010, -0.062, 0.004), from + Vector3(0.002, -0.046, 0.003)], [0.0042, 0.0042, 0.0042, 0.0038, 0.0015], Color("b9c2c8"), 5)


static func _thief_rings() -> Array:
	return FishMesh.smooth([[-0.46, 0.075, 0.075, -0.012], [-0.395, 0.165, 0.155, 0.0], [-0.24, 0.235, 0.215, 0.008], [-0.02, 0.225, 0.19, 0.006], [0.16, 0.135, 0.105, 0.006], [0.29, 0.062, 0.042, 0.006], [0.35, 0.05, 0.022, 0.006]], 3)


## Round in front, thin behind, a mask, whiskers and one gold tooth.
static func _thief(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	var r := _thief_rings()
	var dark := Color("2c2438")
	k.skin(r, 22, func(t: float, h: float) -> Color:
		var c := BayFish.shade(top, belly, h, -0.25)
		c = c.lerp(top.darkened(0.35), 0.8 * smoothstep(0.55, 0.85, sin(t * 30.0 - 1.0)) * smoothstep(0.42, 0.55, t) * smoothstep(-0.3, 0.2, h))
		# The mask goes right round.
		return c.lerp(dark, BayFish.band(t, 0.165 - 0.02 * h, 0.105, 0.02) * smoothstep(-0.35, -0.1, h)), 18.0)
	k.eyes(Vector3(0.128, 0.052, -0.345), Vector3(0.75, 0.12, -0.75), 0.076, Color("f4c94e"))
	var grin: Array = []
	var fat: Array = []
	for i in 11:
		var a := lerpf(-1.0, 1.0, i / 10.0)
		grin.append(Vector3(a * 0.135, -0.075 + 0.055 * a * a + 0.012 * a, -0.446 + 0.105 * a * a))
		fat.append(0.011 * (1.0 - 0.45 * absf(a)))
	k.tube(grin, fat, dark, 6)
	k.lump(Vector3(0.052, -0.078, -0.442), Vector3(0.017, 0.022, 0.010), Color("f7c948"), Color(0, 0, 0, 0), Basis.IDENTITY, 6)
	k.lump(Vector3(0, -0.012, -0.468), Vector3(0.034, 0.024, 0.026), dark, Color(0, 0, 0, 0), Basis.IDENTITY, 7)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var from := Vector3(0.060 * s, -0.035 - 0.014 * i, -0.440)
			k.tube([from, from + Vector3(0.10 * s, 0.014 - 0.022 * i, -0.012), from + Vector3(0.19 * s, 0.030 - 0.055 * i, 0.030)], [0.005, 0.004, 0.0015], belly, 5)
	var edge := fin.lightened(0.3)
	k.web([Vector3(0, 0.045, 0.32), Vector3(0, 0.006, 0.34), Vector3(0, -0.035, 0.32)], [Vector3(0, 0.235, 0.46), Vector3(0, 0.12, 0.60), Vector3(0, -0.10, 0.60), Vector3(0, -0.22, 0.46)], fin, edge, 9.0)
	k.web([Vector3(0, -0.21, 0.02), Vector3(0, -0.13, 0.14)], [Vector3(0, -0.32, 0.13), Vector3(0, -0.20, 0.26)], fin, edge, 5.0)
	# Quick little hands.
	k.webs([Vector3(0.195, -0.045, -0.17), Vector3(0.185, -0.115, -0.13)], [Vector3(0.355, -0.03, -0.09), Vector3(0.375, -0.11, -0.02), Vector3(0.32, -0.19, -0.02), Vector3(0.24, -0.20, -0.05)], fin, edge, 5.0)
	# And every hat it ever stole.
	var y := 0.205
	for i in HATS:
		var s := Soft.new()
		var lean := Basis(Vector3.BACK, 0.13 * sin(i * 2.1 + 0.4)) * Basis(Vector3.RIGHT, 0.07 * cos(i * 1.7))
		y += _hat(s, i, Transform3D(lean.scaled(Vector3.ONE * (1.0 - 0.055 * i)), Vector3(0.012 * sin(i * 2.6), y, -0.225 + 0.008 * cos(i * 3.0))), 7) * (1.0 - 0.055 * i)
		DeepLooks.join(k, s)


## One of its hats at that place, about 0.3 wide. Returns how far up the next one sits.
static func _hat(s: Soft, i: int, at: Transform3D, fine := 11) -> float:
	var b := at.basis
	var ball := func(p: Vector3, radii: Vector3, c: Color) -> void: s.ball(at * p, radii * b.get_scale(), c, b.orthonormalized(), fine)
	var ring := func(p: Vector3, wide: float, thick: float, c: Color) -> void: s.ring(at * p, Vector2(wide, wide) * b.get_scale().x, thick * b.get_scale().x, c, b.orthonormalized())
	match i:
		0:      # a bowler
			var c := Color("3a3140")
			ball.call(Vector3(0, 0.012, 0), Vector3(0.195, 0.020, 0.195), c)
			ball.call(Vector3(0, 0.060, 0), Vector3(0.135, 0.095, 0.135), c.lightened(0.06))
			ring.call(Vector3(0, 0.036, 0), 0.136, 0.014, Color("c9705a"))
			return 0.118
		1:      # straw, with a ribbon
			var c := Color("efcd7a")
			ball.call(Vector3(0, 0.010, 0), Vector3(0.235, 0.017, 0.235), c)
			ring.call(Vector3(0, 0.010, 0), 0.228, 0.014, c.darkened(0.12))
			ball.call(Vector3(0, 0.050, 0), Vector3(0.130, 0.075, 0.130), c.lightened(0.05))
			ring.call(Vector3(0, 0.034, 0), 0.131, 0.015, Color("5f9fc4"))
			return 0.098
		2:      # a sailor's
			ball.call(Vector3(0, 0.034, 0), Vector3(0.150, 0.045, 0.150), Color("f8f4ec"))
			ring.call(Vector3(0, 0.020, 0), 0.140, 0.026, Color("f8f4ec"))
			ring.call(Vector3(0, 0.012, 0), 0.146, 0.011, Color("3e62a8"))
			ball.call(Vector3(0, 0.082, 0), Vector3(0.024, 0.020, 0.024), Color("d9534a"))
			return 0.078
		3:      # wool, with a bobble
			for j in 4:
				ball.call(Vector3(0, 0.024 + 0.026 * j, 0), Vector3(0.138 - 0.016 * j, 0.024, 0.138 - 0.016 * j), Color("d9634f") if j % 2 == 0 else Color("f6e3c2"))
			ball.call(Vector3(0, 0.110, 0), Vector3(0.080, 0.030, 0.080), Color("d9634f"))
			ball.call(Vector3(0, 0.150, 0), Vector3(0.044, 0.042, 0.044), Color("fff6e4"))
			return 0.150
		4:      # a top hat, a bit dented
			var c := Color("2f4a55")
			ball.call(Vector3(0, 0.010, 0), Vector3(0.180, 0.016, 0.180), c)
			for j in 5:
				ball.call(Vector3(0.006 * sin(j * 1.9), 0.034 + 0.030 * j, 0), Vector3(0.105 + 0.005 * absf(j - 2), 0.026, 0.105 + 0.005 * absf(j - 2)), c.lightened(0.05))
			ring.call(Vector3(0, 0.036, 0), 0.108, 0.017, Color("e2b04e"))
			return 0.178
		_:      # and somebody's party hat
			for j in 7:
				var t := j / 6.0
				ball.call(Vector3(0, 0.014 + 0.165 * t, 0), Vector3(0.090 * (1.0 - t) + 0.008, 0.022, 0.090 * (1.0 - t) + 0.008), Color("8a6fc0") if j % 2 == 0 else Color("f2c14e"))
			ball.call(Vector3(0, 0.196, 0), Vector3.ONE * 0.026, Color("ff8fb0"))
			return 0.2
	return 0.1


static func hat_mesh(i: int) -> Mesh:
	if not _made.has(i):
		var s := Soft.new()
		_hat(s, i, Transform3D.IDENTITY)
		_made[i] = s.commit()
	return _made[i]


## As wide as a bed, with a patchwork blanket for a back and a nightcap that has slipped.
static func _sunday(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.45, 0.10, 0.16, -0.01], [-0.38, 0.185, 0.27, 0.0], [-0.20, 0.235, 0.335, 0.004], [0.04, 0.215, 0.30, 0.004], [0.22, 0.125, 0.165, 0.004], [0.33, 0.062, 0.07, 0.004], [0.385, 0.05, 0.035, 0.004]], 3)
	var quilt := [Color("e79a8c"), Color("f3cf8e"), Color("8fc3b4"), Color("b6a2d8"), Color("f6e6cf")]
	k.skin(r, 26, func(t: float, h: float) -> Color:
		var c := BayFish.shade(top, belly, h, -0.2)
		if t > 0.24 and t < 0.86 and h > 0.02:
			var a := int(floorf((t - 0.24) * 11.0))
			var b := int(floorf(h * 3.4))
			var patch: Color = quilt[(a * 3 + b * 2) % quilt.size()]
			var seam := maxf(absf(fposmod((t - 0.24) * 11.0, 1.0) - 0.5), absf(fposmod(h * 3.4, 1.0) - 0.5))
			return patch.lerp(patch.darkened(0.22), smoothstep(0.40, 0.48, seam))
		return c, 0.0)
	# The hem of the blanket, turned over at the neck.
	var hem: Array = []
	var fat: Array = []
	for i in 13:
		var a := lerpf(0.02, PI - 0.02, i / 12.0)
		var p := FishMesh.on_skin(r, -0.245, a if a <= PI / 2 else PI - a, 0.010)
		hem.append(Vector3(p.x * (1.0 if a <= PI / 2 else -1.0), p.y, p.z))
		fat.append(0.026)
	k.tube(hem, fat, Color("fff6e4"), 8)
	for s: float in [-1.0, 1.0]:
		# Shut, and in no hurry.
		var lid: Array = []
		for j in 7:
			var a := lerpf(0.2, PI - 0.2, j / 6.0)
			var p := FishMesh.on_skin(r, -0.372 - 0.030 * cos(a), 0.42 - 0.17 * sin(a), 0.006)
			lid.append(Vector3(p.x * s, p.y, p.z))
		k.tube(lid, [0.004, 0.008, 0.010, 0.010, 0.010, 0.008, 0.004], Color("4a4f7c"), 6)
		k.lump(FishMesh.on_skin(r, -0.395, 0.02, -0.004) * Vector3(s, 1, 1), Vector3(0.036, 0.026, 0.016), Color("f3a3a0"), Color(0, 0, 0, 0), Basis.looking_at(Vector3(s, 0.1, -0.7)), 6)
		k.webs([Vector3(0.30, -0.03, -0.13), Vector3(0.29, -0.09, -0.02)], [Vector3(0.44, -0.10, -0.04), Vector3(0.50, -0.17, 0.08), Vector3(0.38, -0.20, 0.13)], fin, belly, 6.0) if s > 0.0 else null
	k.lump(Vector3(0, -0.055, -0.452), Vector3(0.045, 0.028, 0.018), Color("7d5a78"), Color(0, 0, 0, 0), Basis.IDENTITY, 7)
	k.web([Vector3(0, 0.05, 0.36), Vector3(0, 0.0, 0.38), Vector3(0, -0.045, 0.36)], [Vector3(0, 0.17, 0.50), Vector3(0, 0.07, 0.60), Vector3(0, -0.09, 0.60), Vector3(0, -0.18, 0.49)], fin, belly, 8.0)
	var s2 := Soft.new()
	nightcap(s2, Vector3(0.02, 0.165, -0.315), 0.17, Color("5f76bd"), Basis(Vector3.RIGHT, -0.25))
	DeepLooks.join(k, s2)


## A cap that hangs over to one side, with a bobble at the end. `wide` is half as wide as its rim.
static func nightcap(s: Soft, at: Vector3, wide: float, c: Color, turn := Basis.IDENTITY) -> void:
	var white := Color("fff6e4")
	s.ring(at, Vector2(wide, wide), wide * 0.20, white, turn)
	var points := [Vector3(0, 0, 0), Vector3(0.05, 0.55, 0.05), Vector3(0.45, 0.95, 0.12), Vector3(1.00, 0.86, 0.16), Vector3(1.32, 0.42, 0.16), Vector3(1.40, 0.02, 0.14)]
	var radii := [0.98, 0.84, 0.56, 0.36, 0.22, 0.13]
	var steps := 15
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var r0 := lerpf(radii[mini(int(t0 * 5.0), 4)], radii[mini(int(t0 * 5.0) + 1, 5)], fposmod(t0 * 5.0, 1.0))
		var r1: float = lerpf(radii[mini(int(t1 * 5.0), 4)], radii[mini(int(t1 * 5.0) + 1, 5)], fposmod(t1 * 5.0, 1.0)) if t1 < 1.0 else radii[5]
		s.limb(at + turn * FishKit.curve(points, t0) * wide, at + turn * FishKit.curve(points, t1) * wide, r0 * wide, r1 * wide, c if i % 4 < 2 else c.lightened(0.22), true, 16)
	s.ball(at + turn * (points[5] as Vector3) * wide - Vector3.UP * wide * 0.12, Vector3.ONE * wide * 0.26, white, Basis.IDENTITY, 8)


## A Butterbelly who has never said no: a tall hat, a moustache and a chain that only just meets.
static func _mayor(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	BayFish._butterbelly(k, top, belly, fin, true)
	var s := Soft.new()
	var felt := Color("3b3346")
	var hat := Transform3D(Basis(Vector3.RIGHT, -0.10) * Basis(Vector3.BACK, 0.12), Vector3(0.012, 0.300, -0.245))
	s.ball(hat.origin, Vector3(0.150, 0.016, 0.150), felt, hat.basis, 9)
	for j in 6:
		s.ball(hat * Vector3(0, 0.030 + 0.030 * j, 0), Vector3(0.088 + 0.004 * absf(j - 2), 0.026, 0.088 + 0.004 * absf(j - 2)), felt.lightened(0.05), hat.basis, 7)
	s.ring(hat * Vector3(0, 0.034, 0), Vector2(0.092, 0.092), 0.014, Color("c4493f"), hat.basis)
	for x: float in [-1.0, 1.0]:
		s.chain([Vector3(0.010 * x, -0.018, -0.505), Vector3(0.060 * x, -0.034, -0.500), Vector3(0.108 * x, -0.022, -0.468), Vector3(0.128 * x, 0.010, -0.440)], [0.018, 0.020, 0.012, 0.004], func(_i: int) -> Color: return Color("f4ecdc"))
	var gold := Color("f2c14e")
	for i in 11:
		var a := lerpf(-1.0, 1.0, i / 10.0)
		var at := Vector3(a * 0.205, -0.115 - 0.150 * (1.0 - a * a), -0.335 - 0.055 * (1.0 - a * a))
		s.ball(at, Vector3.ONE * (0.022 if i % 2 else 0.017), gold if i % 2 else gold.darkened(0.12), Basis.IDENTITY, 6)
	s.ball(Vector3(0, -0.302, -0.375), Vector3(0.050, 0.050, 0.016), gold, Basis.IDENTITY, 8)
	s.star(Vector3(0, -0.302, -0.394), 0.042, Color("c4493f"), Basis.IDENTITY)
	DeepLooks.join(k, s)


## A Kettlefin the size of a stove, copper and dented, with a lid that won't stay on.
static func _kettle(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	DeepFish._kettlefin(k, top, belly, fin)
	k.part = 0.0
	k.away = Vector3.ZERO
	var s := Soft.new()
	for i in 5:
		var a := 0.9 + i * 1.3
		s.ball(Vector3(cos(a) * 0.205, 0.045 + 0.075 * sin(i * 2.0), sin(a) * 0.235), Vector3(0.022, 0.022, 0.022), top.lightened(0.24), Basis.IDENTITY, 7)
	for x: float in [-1.0, 1.0]:
		s.chain([Vector3(0.080 * x, 0.150, -0.232), Vector3(0.140 * x, 0.172, -0.205), Vector3(0.195 * x, 0.142, -0.165)], [0.012, 0.019, 0.009], func(_i: int) -> Color: return fin.darkened(0.2))
	DeepLooks.join(k, s)
	k.gloss(0)


# ------------------------------------------------------------------ what they leave you

## One tin sprat, `long` from nose to tail, looking along -Z of `turn`.
static func tin_sprat(s: Soft, at: Vector3, long: float, c: Color, turn := Basis.IDENTITY) -> void:
	var tin := c.lerp(Color("dfe9ee"), 0.55)
	s.ball(at, Vector3(0.17, 0.26, 0.42) * long, tin, turn, 9)
	s.ball(at + turn * Vector3(0, -0.06, -0.03) * long, Vector3(0.15, 0.20, 0.36) * long, tin.lightened(0.2), turn, 8)
	for up: float in [-1.0, 1.0]:
		s.drop(at + turn * Vector3(0, 0, 0.34) * long, at + turn * Vector3(0, 0.24 * up, 0.62) * long, 0.17 * long, 0.04 * long, c, true, turn * Vector3.RIGHT)
	for x: float in [-1.0, 1.0]:
		s.ball(at + turn * Vector3(0.125 * x, 0.05, -0.23) * long, Vector3.ONE * 0.062 * long, Color("2b2230"), Basis.IDENTITY, 6)


static func trim(named: String, c: Color, fig: Figure, kits: Dictionary) -> void:
	match named:
		"sprat_row":
			# Once round you from one shoulder to the other hip, each with the tail of the next in its mouth.
			var s: Soft = kits.back
			var on := func(a: float) -> Vector3: return fig.body_at(a, 0.405 - 0.145 * sin(a + 0.25), 0.050)
			const ROW := 11
			for i in ROW:
				var a := TAU * i / ROW + 0.2
				var at: Vector3 = on.call(a)
				var next: Vector3 = on.call(a + TAU / ROW)
				tin_sprat(s, at, at.distance_to(next) * 1.02, c.lightened(0.10 * (i % 2)), Basis.looking_at(on.call(a + 0.08) - on.call(a - 0.08), Vector3(at.x, 0.12, at.z).normalized()) * Basis(Vector3.BACK, PI / 2))
		"three_hats":
			var s: Soft = kits.face
			var y := Figure.HEAD.y + fig.skull.y - 0.012
			for n in 3:
				var i: int = [1, 2, 4][n]            # not the woolly one: a head has to fit into a bubble window
				var lean := Basis(Vector3.BACK, [0.05, -0.12, 0.17][n])
				var big: float = [1.62, 1.22, 0.85][n]
				y += _hat(s, i, Transform3D(lean.scaled(Vector3.ONE * big), Vector3(0.0, y, 0.015))) * big * 0.93
		"nightcap":
			nightcap(kits.face, Vector3(0, Figure.HEAD.y + fig.skull.y * 0.62, 0.02), fig.skull.x * 0.78, c, Basis(Vector3.RIGHT, 0.10))
		"mayor_chain":
			var s: Soft = kits.torso
			var gold := c.lerp(Color("f2c14e"), 0.5)
			for i in 19:
				var a := lerpf(-1.25, 1.25, i / 18.0)
				var at := fig.body_at(a, 0.565 - 0.155 * (1.0 - pow(a / 1.25, 2.0)), 0.050)
				s.ball(at, Vector3.ONE * (0.024 if i % 2 else 0.018), gold if i % 2 else gold.darkened(0.14), Basis.IDENTITY, 7)
			var low := fig.body_at(0.0, 0.365, 0.058)
			s.ball(low, Vector3(0.068, 0.068, 0.020), gold, Basis.IDENTITY, 12)
			s.star(low + Vector3(0, 0, -0.022), 0.055, Color("c4493f"), Basis.IDENTITY)
		"nobody_hat":
			# There is a hat. This is its ribbon, its feather, and the price.
			var s: Soft = kits.face
			var y := Figure.HEAD.y + fig.skull.y + 0.055
			s.ring(Vector3(0, y, 0.01), Vector2(0.205, 0.205), 0.024, c)
			s.bow(Vector3(0.105, y + 0.004, -0.190), 0.085, c.lightened(0.12), Basis(Vector3.UP, -0.5))
			s.drop(Vector3(-0.150, y - 0.02, -0.135), Vector3(-0.215, y + 0.230, -0.025), 0.078, 0.014, Color("fff6e4"), true, Vector3(-0.4, 0, -1).normalized())
			s.limb(Vector3(0.195, y - 0.005, -0.08), Vector3(0.262, y - 0.085, -0.130), 0.0055, 0.0055, Color("f3e6c8"), true, 5)
			s.box(Vector3(0.264, y - 0.135, -0.132), Vector3(0.080, 0.105, 0.012), Color("fff6e4"))
			s.box(Vector3(0.264, y - 0.135, -0.139), Vector3(0.046, 0.012, 0.004), Color("c4493f"))
		"oven_gloves":
			for i in 2:
				var s: Soft = kits["arm%d" % i]
				var end := fig.hands[i]
				var way := end.normalized()
				s.ball(end + way * 0.018, Vector3(0.118, 0.112, 0.126), c, Basis.IDENTITY, 11)
				s.ball(end + way * 0.005 + Vector3(0.095 * (1.0 if i == 0 else -1.0), 0.045, -0.02), Vector3(0.046, 0.058, 0.046), c, Basis.IDENTITY, 8)
				s.limb(end - way * 0.105, end - way * 0.048, 0.116, 0.112, Color("fff6e4"), false)
				var face := end + way * 0.018 + Vector3(0, 0.0, -0.118)
				s.drop(face + Vector3(0.030, 0, 0), face + Vector3(0.080, 0, 0), 0.040, 0.012, c.darkened(0.35), true, Vector3.FORWARD)
				s.ball(face, Vector3(0.044, 0.026, 0.014), c.darkened(0.35), Basis.IDENTITY, 8)


## In a picture it's behind everybody, half out of the water, as wide as fits. Of one of them
## there is only the hook.
static func behind(id: String) -> Node3D:
	var root := Node3D.new()
	var kind := Legends.species(id)
	var one := MeshInstance3D.new()
	root.add_child(one)
	if id == "nobody":
		one.mesh = Items.mesh_of("moon_moth")
		one.material_override = Scenery.material()
		one.transform = Transform3D(Basis(Vector3.UP, 0.7).scaled(Vector3.ONE * 0.75), Vector3(0.9, 1.95, 4.6))
		return root
	one.mesh = FishMesh.get_mesh(kind)
	one.material_override = FishLook.skin(3.0, true)
	FishMesh.animate(one, kind)
	if id == "mayor":
		one.set_instance_shader_parameter("puff", Vector4(0.20, 0.345, 0.45, 0.50))
	var big := clampf(float(FishDB.get_species(kind).length), 1.7, 2.8)
	var turn := Basis(Vector3.UP, -0.62) * Basis(Vector3.RIGHT, 0.42)
	one.transform = Transform3D(turn * Basis.from_scale(Vector3.ONE * big), Vector3(0.55 + 0.25 * (2.8 - big), 1.55 + 0.42 * (2.8 - big), 5.4))
	return root


## Drops on somebody who can't be seen. They sit all over its skin and run off one by one.
class Wet extends MultiMeshInstance3D:
	const DROPS := 420
	const STOUT := Vector3(1.75, 1.45, 1.0)

	## A stout one with a proper tail, by all accounts.
	func shape() -> void:
		var skin := FishMesh.get_mesh(FishDB.ids().find("sprat")).get_faces()
		var areas := PackedFloat32Array()
		var all := 0.0
		for i in range(0, skin.size(), 3):
			all += (skin[i + 1] - skin[i]).cross(skin[i + 2] - skin[i]).length()
			areas.append(all)
		var many := MultiMesh.new()
		many.transform_format = MultiMesh.TRANSFORM_3D
		many.mesh = TrickLooks.puff()
		many.instance_count = DROPS
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var sit := PackedVector3Array()
		for i in DROPS:
			# As far from the others as a few tries allow, or it looks like snow.
			var best := Vector3.ZERO
			var far := -1.0
			for go in 5:
				var t := mini(areas.bsearch(rng.randf() * all), areas.size() - 1) * 3
				var a := rng.randf()
				var b := rng.randf()
				if a + b > 1.0:
					a = 1.0 - a
					b = 1.0 - b
				var at := (skin[t] + (skin[t + 1] - skin[t]) * a + (skin[t + 2] - skin[t]) * b) * STOUT
				var near := INF
				for p in sit:
					near = minf(near, p.distance_squared_to(at))
				if near > far:
					far = near
					best = at
			sit.append(best)
			many.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * rng.randf_range(0.015, 0.030)), best))
		multimesh = many
		var clear := StandardMaterial3D.new()
		clear.albedo_color = Color("7cc3dc")
		clear.roughness = 0.12
		clear.emission_enabled = true
		clear.emission = Color("dff6fa")
		clear.emission_energy_multiplier = 0.06
		material_override = clear
		cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		top_level = true
		physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF

	func runs(where: Transform3D, wet: float) -> void:
		global_transform = where
		multimesh.visible_instance_count = int(DROPS * clampf(wet, 0.0, 1.0))
