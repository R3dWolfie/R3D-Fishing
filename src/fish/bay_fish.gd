class_name BayFish
## The fish of the bay, each with a shape of its own: you should know who swims there from its
## outline alone. All are 1 long with the nose toward -Z and wear two colours and an accent.

const INK := Color("2a2030")


static func shape(k: FishKit, body: int, top: Color, belly: Color, fin: Color) -> void:
	match body:
		0: _sprat(k, top, belly, fin)
		1: _butterbelly(k, top, belly, fin)
		2: _grumpfish(k, top, belly, fin)
		3: _eel(k, top, belly, fin)
		4: _gob(k, top, belly, fin)
		5: _moonjaw(k, top, belly, fin)
		6: _loach(k, top, belly, fin)
		7: _twain(k, top, belly, fin)
		8: _nightbloom(k, top, belly, fin)
		9: _prismit(k, top, belly, fin)
		10: _beadle(k, top, belly, fin)
		11: _lampion(k, top, belly, fin)
		12: _echo(k, top, belly, fin)


# ------------------------------------------------------------------ paint and small parts

## Dark along the back, light below, with a soft line between them at `line`.
static func shade(top: Color, belly: Color, h: float, line := -0.1) -> Color:
	var c := belly.lerp(top, smoothstep(line - 0.32, line + 0.32, h))
	return c.lerp(top.darkened(0.32), smoothstep(0.45, 1.0, h))


## 1 in a stripe around `at`, `wide` across, with soft edges.
static func band(t: float, at: float, wide: float, soft := 0.03) -> float:
	return 1.0 - smoothstep(wide * 0.5 - soft, wide * 0.5 + soft, absf(t - at))


## A small smile across the front of the face.
static func smile(k: FishKit, at: Vector3, wide: float, drop: float, back: float, col: Color, thick := 0.007) -> void:
	var points: Array = []
	var radii: Array = []
	for i in 7:
		var t := lerpf(-1.0, 1.0, i / 6.0)
		points.append(at + Vector3(t * wide, drop * t * t, back * t * t))
		radii.append(thick * (1.0 - 0.4 * absf(t)))
	k.tube(points, radii, col, 5)


## Rosy cheeks, flat on the skin.
static func cheeks(k: FishKit, rings: Array, z: float, a: float, size: float, col: Color) -> void:
	var p := FishMesh.on_skin(rings, z, a, -size * 0.12)
	var out := Vector3(cos(a), sin(a) * 0.6, -0.35).normalized()
	for s: float in [-1.0, 1.0]:
		var o := Vector3(out.x * s, out.y, out.z)
		k.lump(Vector3(p.x * s, p.y, p.z), Vector3(size, size * 0.8, size * 0.32), col, Color(0, 0, 0, 0), Basis.looking_at(o), 6)


## Round spots of light or colour lying on the skin.
static func spots(k: FishKit, rings: Array, points: Array, size: float, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		for i in points.size():
			var p: Array = points[i]
			var at := FishMesh.on_skin(rings, p[0], p[1], 0.0)
			var u := FishMesh.on_skin(rings, p[0], p[1] + 0.1, 0.0) - FishMesh.on_skin(rings, p[0], p[1] - 0.1, 0.0)
			var v := FishMesh.on_skin(rings, p[0] + 0.02, p[1], 0.0) - FishMesh.on_skin(rings, p[0] - 0.02, p[1], 0.0)
			var n := u.cross(v).normalized()
			if n.dot(Vector3(at.x, at.y, 0)) < 0.0:
				n = -n
			var m := Vector3(s, 1, 1)
			var much: float = size * (p[2] if p.size() > 2 else 1.0)
			k.lump(at * m, Vector3(much, much, much * 0.35), col, Color(0, 0, 0, 0), Basis.looking_at(n * m, Vector3.UP if absf(n.y) < 0.95 else Vector3.BACK), 5)


# ------------------------------------------------------------------ the bay

## Small and silver, quick and round-eyed, with a deep fork for a tail.
static func _sprat(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.49, 0.035, 0.03, 0.005], [-0.43, 0.1, 0.075, 0.0], [-0.27, 0.165, 0.112, -0.005], [-0.04, 0.165, 0.105, -0.008], [0.16, 0.09, 0.055, 0.0], [0.29, 0.042, 0.024, 0.0], [0.35, 0.036, 0.014, 0.0]], 3)
	var line := top.lightened(0.32)
	k.skin(r, 18, func(t: float, h: float) -> Color:
		var c := shade(top.darkened(0.10), belly.lerp(top, 0.34), h, -0.12)
		# One bright stripe from the eye to the tail, where back and belly meet.
		return c.lerp(MeshKit.glow(line, 0.12), band(h, 0.10, 0.20, 0.10) * smoothstep(0.16, 0.3, t)), 24.0)
	var edge := fin.lightened(0.45)
	k.web([Vector3(0, 0.034, 0.31), Vector3(0, 0.0, 0.33), Vector3(0, -0.034, 0.31)], [Vector3(0, 0.215, 0.56), Vector3(0, 0.075, 0.47), Vector3(0, 0.0, 0.415), Vector3(0, -0.075, 0.47), Vector3(0, -0.215, 0.56)], fin, edge, 10.0)
	k.web([Vector3(0, 0.155, -0.13), Vector3(0, 0.145, -0.01), Vector3(0, 0.115, 0.08)], [Vector3(0, 0.27, -0.04), Vector3(0, 0.25, 0.08), Vector3(0, 0.155, 0.17)], fin, edge, 7.0)
	k.web([Vector3(0, -0.15, 0.03), Vector3(0, -0.105, 0.14)], [Vector3(0, -0.23, 0.12), Vector3(0, -0.13, 0.22)], fin, edge, 5.0)
	k.webs([Vector3(0.098, -0.03, -0.22), Vector3(0.1, -0.075, -0.18)], [Vector3(0.205, -0.045, -0.06), Vector3(0.2, -0.11, -0.03), Vector3(0.15, -0.15, -0.07)], fin.lightened(0.1), edge, 6.0)
	k.eyes(Vector3(0.062, 0.03, -0.365), Vector3(1, 0.12, -0.42), 0.068, Color("ffcf4f"))
	smile(k, Vector3(0, -0.028, -0.497), 0.026, 0.012, 0.03, top.darkened(0.55), 0.006)


## Small lights that come out round the star minnow at night and trail along with it.
static func stars(k: FishKit, light: Color) -> void:
	for i in 7:
		var a := i * 2.4
		k.part = 0.1 + i * 0.12
		k.away = Vector3(cos(a) * 0.20, sin(a) * 0.24, 0.10 + 0.13 * i)
		k.lump(Vector3(0, 0.02 * sin(a), -0.18 + 0.07 * i), Vector3.ONE * (0.034 - 0.003 * i), MeshKit.glow(light, 0.95), Color(0, 0, 0, 0), Basis.IDENTITY, 5)
	k.part = 0.0
	k.away = Vector3.ZERO


## A round golden plate with wings like a butterfly, held up by streamers.
## `round_` is for one that blows itself up as big as a room: then you'd see the corners.
static func _butterbelly(k: FishKit, top: Color, belly: Color, fin: Color, round_ := false) -> void:
	var r := FishMesh.smooth([[-0.475, 0.05, 0.05, -0.035], [-0.425, 0.125, 0.1, -0.02], [-0.28, 0.275, 0.17, 0.0], [-0.06, 0.345, 0.2, 0.0], [0.13, 0.265, 0.145, 0.0], [0.26, 0.11, 0.062, 0.0], [0.325, 0.062, 0.03, 0.0]], 5 if round_ else 3)
	var stripe := fin.darkened(0.16)
	k.skin(r, 44 if round_ else 22, func(t: float, h: float) -> Color:
		var c := shade(top, belly, h, -0.32)
		# Two stripes that bend with the round of the body, and a blush on the belly.
		var bent := t - 0.05 * (1.0 - h * h)
		c = c.lerp(stripe, band(bent, 0.27, 0.11) * smoothstep(-1.0, -0.4, h))
		c = c.lerp(stripe, band(bent, 0.62, 0.13) * smoothstep(-0.95, -0.3, h))
		return c.lerp(Color("fff8dc"), 0.7 * band(bent, 0.355, 0.03, 0.02)), 20.0)
	var pale := Color("fff3c4")
	k.lump(Vector3(0, -0.028, -0.485), Vector3(0.036, 0.022, 0.03), stripe.lightened(0.15))
	k.lump(Vector3(0, -0.062, -0.475), Vector3(0.032, 0.018, 0.028), stripe.lightened(0.05))
	# Wings, broad at the end, with an eye to look back at you.
	k.webs([Vector3(0.175, 0.1, -0.17), Vector3(0.2, 0.05, -0.05), Vector3(0.18, -0.01, 0.06)], [Vector3(0.36, 0.33, -0.09), Vector3(0.53, 0.33, 0.1), Vector3(0.52, 0.17, 0.25), Vector3(0.32, 0.03, 0.24)], top.lightened(0.05), pale, 9.0, Vector3(0, 0.05, 0), 12, 6)
	for s: float in [-1.0, 1.0]:
		for up: float in [-1.0, 1.0]:
			var at := Vector3(0.40 * s, 0.215 + 0.006 * up, 0.105)
			var turn := Basis(Vector3(0.0, 0.0, 1.0), 0.5 * s)
			k.lump(at, Vector3(0.062, 0.012, 0.058), stripe.darkened(0.45), Color(0, 0, 0, 0), turn, 6)
			k.lump(at + turn * Vector3(0, 0.005 * up, 0), Vector3(0.034, 0.013, 0.032), MeshKit.glow(Color("6fd6ff"), 0.45), Color(0, 0, 0, 0), turn, 6)
	k.webs([Vector3(0.18, -0.1, -0.08), Vector3(0.15, -0.14, 0.05)], [Vector3(0.38, -0.2, 0.05), Vector3(0.36, -0.27, 0.19), Vector3(0.23, -0.22, 0.22)], stripe, pale, 6.0)
	# Streamers above and below, longer than the fish.
	k.web([Vector3(0, 0.3, -0.21), Vector3(0, 0.335, -0.06), Vector3(0, 0.255, 0.12), Vector3(0, 0.12, 0.24)], [Vector3(0, 0.44, -0.12), Vector3(0, 0.56, 0.14), Vector3(0, 0.50, 0.60), Vector3(0, 0.30, 0.42)], top, pale, 13.0, false, Vector3(0, 0.02, 0), 16, 6)
	k.web([Vector3(0, -0.31, -0.14), Vector3(0, -0.33, -0.02), Vector3(0, -0.25, 0.12), Vector3(0, -0.12, 0.24)], [Vector3(0, -0.41, -0.02), Vector3(0, -0.49, 0.18), Vector3(0, -0.46, 0.54), Vector3(0, -0.27, 0.40)], top, pale, 12.0, false, Vector3(0, -0.02, 0), 16, 6)
	k.web([Vector3(0, 0.055, 0.29), Vector3(0, 0.0, 0.31), Vector3(0, -0.055, 0.29)], [Vector3(0, 0.19, 0.49), Vector3(0, 0.07, 0.515), Vector3(0, -0.07, 0.515), Vector3(0, -0.19, 0.49)], stripe, pale, 9.0)
	k.eyes(Vector3(0.105, 0.055, -0.345), Vector3(1, 0.1, -0.62), 0.088, Color("3fb6d8"))
	cheeks(k, r, -0.33, -0.45, 0.034, Color("ff9a6b"))


## All chin and eyebrows, with a crown of spikes. He's fine. That's his face.
static func _grumpfish(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.455, 0.15, 0.17, 0.0], [-0.38, 0.25, 0.25, 0.015], [-0.18, 0.32, 0.30, 0.02], [0.04, 0.285, 0.245, 0.02], [0.2, 0.16, 0.125, 0.02], [0.3, 0.085, 0.055, 0.02], [0.345, 0.075, 0.035, 0.02]], 3)
	var dark := top.darkened(0.30)
	k.skin(r, 22, func(t: float, h: float) -> Color:
		var c := shade(top, belly, h, -0.42)
		# Broad saddles over the back, each ending in a soft point.
		var saddle := maxf(band(t, 0.36, 0.12 + 0.07 * h), maxf(band(t, 0.58, 0.10 + 0.07 * h), band(t, 0.79, 0.07 + 0.05 * h)))
		return c.lerp(dark, saddle * smoothstep(-0.25, 0.35, h) * 0.85), 17.0)
	# The jaw juts out further than the rest of the face.
	k.lump(Vector3(0, -0.15, -0.395), Vector3(0.225, 0.105, 0.165), belly.lerp(top, 0.18), belly.lightened(0.12), Basis.IDENTITY, 9)
	var frown: Array = []
	for i in 9:
		var a := lerpf(-1.25, 1.25, i / 8.0)
		frown.append(Vector3(sin(a) * 0.215, -0.066 - 0.045 * absf(sin(a)) ** 2.0, -0.40 - cos(a) * 0.118))
	k.tube(frown, [0.012, 0.015, 0.016, 0.017, 0.017, 0.017, 0.016, 0.015, 0.012], dark.darkened(0.45), 6)
	for s: float in [-1.0, 1.0]:
		k.tube([Vector3(0.108 * s, -0.085, -0.515), Vector3(0.116 * s, -0.03, -0.53), Vector3(0.122 * s, 0.012, -0.522)], [0.026, 0.02, 0.008], Color("fff6e0"), 8)
		# Brows, thick as thumbs, low in the middle.
		k.tube([Vector3(0.055 * s, 0.158, -0.475), Vector3(0.13 * s, 0.215, -0.445), Vector3(0.225 * s, 0.255, -0.36)], [0.032, 0.043, 0.028], dark.darkened(0.12), 8)
	var gold := Color("f2c063")
	# The crown: a web hung between spines.
	k.web([Vector3(0, 0.30, -0.33), Vector3(0, 0.335, -0.16), Vector3(0, 0.30, 0.04), Vector3(0, 0.175, 0.21)], [Vector3(0, 0.42, -0.31), Vector3(0, 0.54, -0.11), Vector3(0, 0.50, 0.14), Vector3(0, 0.30, 0.33)], fin, gold, 7.0, false, Vector3.ZERO, 15)
	for i in 6:
		var t := i / 5.0
		var foot := FishKit.curve([Vector3(0, 0.29, -0.33), Vector3(0, 0.325, -0.16), Vector3(0, 0.29, 0.04), Vector3(0, 0.165, 0.21)], t)
		var tip := FishKit.curve([Vector3(0, 0.455, -0.325), Vector3(0, 0.60, -0.10), Vector3(0, 0.55, 0.17), Vector3(0, 0.33, 0.36)], t)
		k.tube([foot, foot.lerp(tip, 0.6) + Vector3(0, 0.012, -0.012), tip], [0.021, 0.014, 0.005], fin.lerp(gold, 0.35), 6, gold)
	k.web([Vector3(0, 0.09, 0.31), Vector3(0, 0.02, 0.33), Vector3(0, -0.05, 0.31)], [Vector3(0, 0.235, 0.46), Vector3(0, 0.10, 0.545), Vector3(0, -0.06, 0.545), Vector3(0, -0.195, 0.46)], fin, gold, 8.0)
	k.web([Vector3(0, -0.25, 0.05), Vector3(0, -0.13, 0.2)], [Vector3(0, -0.37, 0.16), Vector3(0, -0.24, 0.32)], fin, gold, 5.0)
	# Big paddles he leans on.
	k.webs([Vector3(0.27, 0.02, -0.12), Vector3(0.27, -0.14, -0.1)], [Vector3(0.43, 0.13, 0.08), Vector3(0.50, 0.0, 0.17), Vector3(0.45, -0.17, 0.17), Vector3(0.33, -0.27, 0.06)], fin.lightened(0.06), gold, 7.0, Vector3(0.05, 0, 0), 10)
	k.eyes(Vector3(0.158, 0.105, -0.385), Vector3(0.7, 0.08, -0.85), 0.093, Color("ffb52e"))


## A long green ribbon, ringed like a stocking, with a hem that never ends.
static func _eel(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	var r := [[-0.5, 0.026, 0.026, 0.0], [-0.488, 0.045, 0.045, 0.0], [-0.462, 0.062, 0.062, 0.0], [-0.425, 0.066, 0.064, 0.0], [-0.385, 0.057, 0.053, 0.0]]
	for i in 26:
		var t := i / 25.0
		r.append([-0.35 + t * 0.83, lerpf(0.055, 0.010, t * t), lerpf(0.05, 0.007, t * t), 0.0])
	var light := Color("b6e97c")
	k.skin(r, 14, func(t: float, h: float) -> Color:
		var c := shade(top.darkened(0.12), belly, h, -0.35)
		var ring := smoothstep(0.30, 0.52, absf(fposmod(t * 10.0, 1.0) - 0.5) * 2.0)
		return c.lerp(light, (1.0 - ring) * smoothstep(-0.8, -0.1, h) * smoothstep(0.12, 0.2, t) * 0.85), 0.0)
	var hem := Color("d6f59a")
	k.sail(-0.33, 0.475, func(z: float) -> Vector3: return FishMesh.on_skin(r, z, PI / 2, -0.004),
		func(t: float) -> float: return (0.075 + 0.012 * sin(t * 30.0)) * smoothstep(0.0, 0.08, t) * (1.0 - 0.5 * t), Vector3.UP, 0.35, fin, hem, 34.0, 34)
	k.sail(-0.05, 0.475, func(z: float) -> Vector3: return FishMesh.on_skin(r, z, -PI / 2, -0.004),
		func(t: float) -> float: return (0.05 + 0.008 * sin(t * 24.0)) * smoothstep(0.0, 0.1, t) * (1.0 - 0.45 * t), Vector3.DOWN, 0.35, fin, hem, 24.0, 24)
	# A round end where both hems meet.
	k.web([Vector3(0, 0.012, 0.465), Vector3(0, -0.012, 0.465)], [Vector3(0, 0.05, 0.50), Vector3(0, 0.02, 0.545), Vector3(0, -0.02, 0.545), Vector3(0, -0.035, 0.50)], fin, hem, 5.0)
	var beads: Array = []
	for i in 9:
		beads.append([-0.31 + i * 0.083, 0.12, 1.0 - 0.055 * i])
	spots(k, r, beads, 0.012, MeshKit.glow(Color("eaff9e"), 0.75))
	k.webs([Vector3(0.05, -0.005, -0.375), Vector3(0.05, -0.028, -0.345)], [Vector3(0.115, 0.0, -0.325), Vector3(0.12, -0.03, -0.29), Vector3(0.085, -0.055, -0.295)], fin, hem, 5.0)
	for s: float in [-1.0, 1.0]:
		k.tube([Vector3(0.02 * s, -0.012, -0.497), Vector3(0.055 * s, -0.03, -0.525), Vector3(0.085 * s, -0.062, -0.515)], [0.006, 0.005, 0.002], hem, 5)
	k.eyes(Vector3(0.043, 0.026, -0.455), Vector3(1, 0.35, -0.55), 0.031, Color("ffcf45"))
	smile(k, Vector3(0, -0.016, -0.507), 0.024, 0.01, 0.025, top.darkened(0.6), 0.0035)


## Mostly mouth, with a lamp to read by.
static func _gob(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.40, 0.17, 0.20, 0.09], [-0.34, 0.25, 0.28, 0.065], [-0.17, 0.32, 0.335, 0.03], [0.05, 0.285, 0.265, 0.01], [0.21, 0.155, 0.13, 0.0], [0.32, 0.08, 0.055, 0.0], [0.36, 0.07, 0.035, 0.0]], 3)
	k.skin(r, 22, func(t: float, h: float) -> Color:
		var c := shade(top, belly, h, -0.45)
		return c.lerp(top.lightened(0.16), 0.55 * smoothstep(0.2, 0.9, sin(t * 21.0 + h * 5.0) * sin(h * 7.0 + t * 9.0))), 0.0)
	# A wide lower lip hangs open under a throat that glows a little.
	k.lump(Vector3(0, -0.03, -0.35), Vector3(0.235, 0.15, 0.085), MeshKit.glow(Color("7a2f74"), 0.3), MeshKit.glow(Color("4a1c55"), 0.2), Basis.IDENTITY, 8)
	k.lump(Vector3(0, -0.205, -0.36), Vector3(0.285, 0.105, 0.20), belly, belly.lightened(0.16), Basis.IDENTITY, 9)
	var lip: Array = []
	var upper: Array = []
	for i in 11:
		var a := lerpf(-1.45, 1.45, i / 10.0)
		lip.append(Vector3(sin(a) * 0.265, -0.135 + 0.03 * absf(sin(a)), -0.36 - cos(a) * 0.175))
		upper.append(Vector3(sin(a) * 0.262, 0.055 - 0.145 * absf(sin(a)) ** 3.0, -0.355 - cos(a) * 0.075))
	k.tube(lip, [0.022, 0.03, 0.033, 0.035, 0.036, 0.036, 0.036, 0.035, 0.033, 0.03, 0.022], belly.darkened(0.05), 8)
	k.tube(upper, [0.028, 0.036, 0.04, 0.042, 0.043, 0.043, 0.043, 0.042, 0.04, 0.036, 0.028], top.lightened(0.06), 8)
	# Five round pegs for teeth, none quite straight.
	var tooth := Color("f8f3df")
	for i in 5:
		var a := -0.9 + i * 0.45
		var foot := Vector3(sin(a) * 0.255, -0.12, -0.36 - cos(a) * 0.17)
		k.tube([foot, foot + Vector3(0.006 * sin(i * 2.0), 0.05, 0.006), foot + Vector3(0.01 * sin(i * 2.0), 0.082 - 0.02 * (i % 2), 0.012)], [0.027, 0.024, 0.013], tooth, 7)
	# The lamp on its stalk.
	var light := MeshKit.glow(Color("8dffd6"), 1.0)
	k.tube([Vector3(0, 0.32, -0.17), Vector3(0, 0.46, -0.21), Vector3(0, 0.555, -0.34), Vector3(0, 0.55, -0.50), Vector3(0, 0.485, -0.595)], [0.03, 0.022, 0.018, 0.015, 0.014], top.lightened(0.1), 8, Color("6fd8bd"))
	k.lump(Vector3(0, 0.42, -0.625), Vector3(0.078, 0.086, 0.078), light, Color(0, 0, 0, 0), Basis.IDENTITY, 8)
	k.lump(Vector3(0, 0.487, -0.605), Vector3(0.036, 0.024, 0.036), Color("5fae9b"), Color(0, 0, 0, 0), Basis.IDENTITY, 6)
	var freckles: Array = []
	for i in 9:
		freckles.append([-0.2 + i * 0.052, 0.18 + 0.55 * sin(i * 2.3), 0.6 + 0.4 * absf(sin(i * 1.7))])
	spots(k, r, freckles, 0.024, MeshKit.glow(Color("7dffcf"), 0.7))
	var teal := Color("6fe0c6")
	k.web([Vector3(0, 0.075, 0.33), Vector3(0, 0.0, 0.345), Vector3(0, -0.075, 0.33)], [Vector3(0, 0.225, 0.49), Vector3(0, 0.09, 0.56), Vector3(0, -0.09, 0.56), Vector3(0, -0.225, 0.49)], fin, teal, 9.0)
	k.web([Vector3(0, 0.33, -0.08), Vector3(0, 0.29, 0.05), Vector3(0, 0.17, 0.2)], [Vector3(0, 0.45, 0.02), Vector3(0, 0.45, 0.17), Vector3(0, 0.28, 0.33)], fin, teal, 7.0)
	k.web([Vector3(0, -0.26, 0.05), Vector3(0, -0.14, 0.2)], [Vector3(0, -0.36, 0.19), Vector3(0, -0.23, 0.32)], fin, teal, 5.0)
	k.webs([Vector3(0.3, -0.02, -0.08), Vector3(0.28, -0.13, -0.05)], [Vector3(0.47, 0.03, 0.1), Vector3(0.51, -0.1, 0.17), Vector3(0.40, -0.22, 0.12)], fin, teal, 7.0, Vector3(0.03, 0.02, 0), 9)
	k.eyes(Vector3(0.185, 0.205, -0.335), Vector3(0.7, 0.32, -0.85), 0.088, Color("a8f5d8"), 0.5)


## Long and quiet as a boat, with wings, a tail like a new moon and a row of moons on its side.
static func _moonjaw(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.5, 0.022, 0.026, 0.004], [-0.45, 0.058, 0.055, 0.0], [-0.33, 0.105, 0.088, -0.004], [-0.12, 0.128, 0.105, -0.004], [0.1, 0.1, 0.075, 0.0], [0.28, 0.05, 0.034, 0.0], [0.385, 0.024, 0.017, 0.0], [0.42, 0.024, 0.012, 0.0]], 3)
	k.skin(r, 20, func(t: float, h: float) -> Color:
		var c := shade(top.lerp(Color("5b7cab"), 0.45), belly, h, -0.12)
		# Faint bars over the back, like light through ripples.
		var bars := smoothstep(0.35, 0.9, sin(t * 46.0 + h * 2.0))
		return c.lerp(top.darkened(0.42), bars * smoothstep(0.15, 0.7, h) * 0.5), 34.0)
	var edge := MeshKit.glow(Color("9cc4ea"), 0.16)
	k.webs([Vector3(0.088, 0.015, -0.24), Vector3(0.095, 0.0, -0.06)], [Vector3(0.23, 0.045, -0.15), Vector3(0.40, 0.075, 0.03), Vector3(0.40, 0.05, 0.15), Vector3(0.20, 0.0, 0.10)], fin, edge, 10.0, Vector3(0, 0.025, 0), 12, 6)
	k.webs([Vector3(0.075, -0.05, 0.05), Vector3(0.055, -0.045, 0.13)], [Vector3(0.14, -0.10, 0.11), Vector3(0.17, -0.125, 0.20), Vector3(0.10, -0.075, 0.21)], fin, edge, 6.0)
	k.web([Vector3(0, 0.026, 0.385), Vector3(0, 0.0, 0.41), Vector3(0, -0.026, 0.385)], [Vector3(0, 0.27, 0.60), Vector3(0, 0.12, 0.50), Vector3(0, 0.0, 0.455), Vector3(0, -0.12, 0.50), Vector3(0, -0.27, 0.60)], fin, edge, 14.0, false, Vector3.ZERO, 16)
	k.web([Vector3(0, 0.12, -0.13), Vector3(0, 0.115, -0.02), Vector3(0, 0.09, 0.1)], [Vector3(0, 0.225, 0.0), Vector3(0, 0.24, 0.12), Vector3(0, 0.12, 0.19)], fin, edge, 9.0)
	k.web([Vector3(0, -0.085, 0.14), Vector3(0, -0.05, 0.25)], [Vector3(0, -0.17, 0.25), Vector3(0, -0.08, 0.33)], fin, edge, 6.0)
	# The moons: full at the shoulder, thinner and thinner toward the tail.
	var light := MeshKit.glow(Color("e6f6ff"), 0.9)
	for s: float in [-1.0, 1.0]:
		for i in 6:
			var z := -0.235 + i * 0.088
			var big := 0.030 - i * 0.0026
			var bite := 2.0 - i * 0.28                 # how much of the round is lit
			var foot: Array = []
			var rim: Array = []
			for j in 9:
				var a := PI * j / 8.0 - PI / 2
				var outer := Vector2(-cos(a), sin(a)) * big
				var inner := Vector2(-cos(a) * (1.0 - bite), sin(a)) * big
				for pair: Array in [[outer, rim], [inner, foot]]:
					var q: Vector2 = pair[0]
					pair[1].append(FishMesh.on_skin(r, z + q.x, 0.14 + q.y * 10.0, 0.004) * Vector3(s, 1, 1))
			for j in 8:
				k.fin(foot[j], rim[j], rim[j + 1], light)
				k.fin(foot[j], rim[j + 1], foot[j + 1], light)
	# A long quiet mouth.
	for s: float in [-1.0, 1.0]:
		k.tube([Vector3(0.0, -0.012, -0.522), Vector3(0.026 * s, -0.014, -0.497), Vector3(0.05 * s, -0.018, -0.455), Vector3(0.066 * s, -0.012, -0.41)], [0.005, 0.006, 0.006, 0.003], top.darkened(0.6), 5)
	k.eyes(Vector3(0.054, 0.03, -0.405), Vector3(1, 0.22, -0.4), 0.042, Color("fff0a0"), 0.6, true)


## It never needed eyes. It has feathers for ears instead, and a smile.
static func _loach(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	var r := FishMesh.smooth([[-0.5, 0.075, 0.11, -0.012], [-0.44, 0.125, 0.165, 0.0], [-0.33, 0.135, 0.165, 0.004], [-0.22, 0.118, 0.125, 0.0], [-0.05, 0.13, 0.12, 0.0], [0.16, 0.095, 0.075, 0.0], [0.34, 0.045, 0.03, 0.0], [0.42, 0.02, 0.012, 0.0]], 3)
	k.skin(r, 20, func(t: float, h: float) -> Color:
		var c := belly.darkened(0.05).lerp(top.lerp(Color("e0808c"), 0.38), smoothstep(-0.45, 0.4, h))
		# Freckles of a deeper pink over its back.
		var spot := smoothstep(0.35, 0.8, sin(t * 31.0 + h * 2.0) * sin(h * 6.5 + t * 7.0 + 0.6))
		return c.lerp(Color("cf6478"), spot * 0.55 * smoothstep(-0.1, 0.5, h)), 0.0)
	var pink := Color("ff7f9c")
	var glowing := MeshKit.glow(pink.lightened(0.2), 0.3)
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var foot := Vector3(0.135 * s, 0.02 + 0.045 * i, -0.33 + 0.025 * i)
			var way := Vector3((0.20 - 0.03 * i) * s, 0.03 + 0.085 * i, 0.10 + 0.01 * i)
			var mid := foot + way * 0.55 + Vector3(0, 0.03, -0.012)
			var tip := foot + way
			k.tube([foot, mid, tip], [0.02, 0.014, 0.006], pink, 7)
			# Soft fringe on both sides of each branch.
			for up: float in [-1.0, 1.0]:
				var hang := Vector3(0.02 * s, 0.052 * up, 0.045)
				k.web([foot + way * 0.12, mid, tip], [foot + way * 0.2 + hang * 0.6, mid + hang, tip + hang * 0.55 + way * 0.06], pink, glowing, 8.0, true, Vector3.ZERO, 9, 3)
		for i in 2:
			var from := Vector3((0.05 + 0.035 * i) * s, -0.035, -0.505 + 0.02 * i)
			k.tube([from, from + Vector3(0.06 * s, -0.035 - 0.02 * i, -0.06 + 0.03 * i), from + Vector3(0.14 * s, -0.09, -0.04 + 0.05 * i)], [0.011, 0.008, 0.003], fin, 6)
		# Shut eyes, quite content.
		var lid: Array = []
		for j in 6:
			var a := lerpf(0.25, PI - 0.25, j / 5.0)
			lid.append(Vector3((0.115 + 0.018 * sin(a)) * s, 0.052 - 0.022 * sin(a), -0.452 - 0.032 * cos(a) * -1.0))
		k.tube(lid, [0.004, 0.007, 0.008, 0.008, 0.007, 0.004], top.darkened(0.55), 5)
		k.webs([Vector3(0.115, -0.05, -0.2), Vector3(0.115, -0.08, -0.12)], [Vector3(0.25, -0.06, -0.12), Vector3(0.275, -0.11, -0.02), Vector3(0.2, -0.15, -0.01)], fin, belly, 6.0) if s > 0.0 else null
	cheeks(k, r, -0.43, -0.28, 0.03, Color("ff9fae"))
	smile(k, Vector3(0, -0.032, -0.522), 0.055, 0.024, 0.03, top.darkened(0.55), 0.008)
	# One soft fin all round the back half, like a tadpole's.
	k.web([Vector3(0, 0.125, -0.06), Vector3(0, 0.09, 0.17), Vector3(0, 0.02, 0.4), Vector3(0, -0.09, 0.17), Vector3(0, -0.12, 0.02)], [Vector3(0, 0.17, 0.02), Vector3(0, 0.215, 0.27), Vector3(0, 0.0, 0.60), Vector3(0, -0.19, 0.29), Vector3(0, -0.155, 0.08)], fin, belly, 22.0, false, Vector3.ZERO, 26)


# ------------------------------------------------------------------ the odd ones

## Two halves of one fish, held together by a thread of light. Inside they're bright.
## With `only` -1 or 1 it's just the left or the right one, for when they go their own ways.
static func _twain(k: FishKit, top: Color, belly: Color, fin: Color, only := 0.0) -> void:
	k.parts = only == 0.0
	var rings := FishMesh.smooth([[-0.485, 0.04, 0.035, -0.008], [-0.425, 0.13, 0.095, 0.0], [-0.25, 0.235, 0.165, 0.012], [-0.02, 0.225, 0.155, 0.01], [0.17, 0.125, 0.085, 0.0], [0.30, 0.055, 0.035, 0.0], [0.345, 0.05, 0.02, 0.0]], 3)
	var light := MeshKit.glow(belly, 0.7)
	var deep := MeshKit.glow(belly.darkened(0.35), 0.5)
	var sides := 11
	for s: float in [-1.0, 1.0]:
		if only * s < 0.0:
			continue
		k.part = 0.25 if s < 0.0 else 0.75
		k.away = Vector3(0.36 * s, 0.05 * s, 0.1 * s)
		k.half_skin(rings, sides, s, func(t: float, h: float) -> Color:
			var c := shade(top, top.lightened(0.18), h, -0.5)
			# Seams of light run up from the cut.
			var seam := band(absf(h), 1.0, 0.24, 0.10) + 0.8 * band(t + 0.10 * h * h, 0.50, 0.035, 0.022) + 0.8 * band(t + 0.10 * h * h, 0.70, 0.03, 0.02)
			return c.lerp(light, clampf(seam, 0.0, 1.0)), 20.0)
		# The cut: ribs of light from the edge to the middle, like a geode.
		for i in rings.size() - 1:
			var m := Vector3(0.002 * s, 0, 0)
			var bone0 := Vector3(0.032 * s, rings[i][3], rings[i][0])
			var bone1 := Vector3(0.032 * s, rings[i + 1][3], rings[i + 1][0])
			for e: float in [-1.0, 1.0]:
				var a0 := Vector3(0, e * float(rings[i][1]) + float(rings[i][3]), rings[i][0]) + m
				var a1 := Vector3(0, e * float(rings[i + 1][1]) + float(rings[i + 1][3]), rings[i + 1][0]) + m
				k.fin(a0, a1, bone1, light if i % 2 else deep)
				k.fin(a0, bone1, bone0, light if i % 2 else deep)
		# Every half has its own tail, its own wing and one eye.
		k.web([Vector3(0.012 * s, 0.045 * s, 0.31), Vector3(0.012 * s, -0.01 * s, 0.33)], [Vector3(0.05 * s, 0.225 * s, 0.56), Vector3(0.04 * s, 0.11 * s, 0.53), Vector3(0.03 * s, 0.0, 0.44)], fin, light, 7.0)
		k.web([Vector3(0.15 * s, 0.03, -0.16), Vector3(0.15 * s, -0.04, -0.03)], [Vector3(0.29 * s, 0.10, 0.0), Vector3(0.38 * s, 0.03, 0.17), Vector3(0.24 * s, -0.06, 0.16)], fin, light, 7.0, true, Vector3(0, 0.03, 0))
		k.web([Vector3(0.015 * s, 0.23 * s, -0.16), Vector3(0.015 * s, 0.22 * s, -0.02), Vector3(0.015 * s, 0.13 * s, 0.14)], [Vector3(0.03 * s, 0.37 * s, -0.02), Vector3(0.035 * s, 0.42 * s, 0.17), Vector3(0.025 * s, 0.24 * s, 0.28)], fin, light, 8.0)
		k.one_eye(Vector3(0.108 * s, 0.05, -0.335), Vector3(s, 0.12, -0.55), 0.072, Color("ffe27a"))
	if only != 0.0:
		return
	# The thread stays in the middle.
	k.away = Vector3.ZERO
	for i in 7:
		k.part = 0.1 + i * 0.12
		k.lump(Vector3(0, 0.012 * sin(i * 1.9), -0.36 + i * 0.1), Vector3.ONE * (0.02 + 0.012 * (i % 2)), MeshKit.glow(Color("fff6d8"), 1.0), Color(0, 0, 0, 0), Basis.IDENTITY, 5)


## A pod that opens into a flower of light.
static func _nightbloom(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var r := FishMesh.smooth([[-0.3, 0.04, 0.04, 0.0], [-0.24, 0.095, 0.095, 0.0], [-0.1, 0.135, 0.135, 0.0], [0.08, 0.115, 0.115, 0.0], [0.24, 0.06, 0.06, 0.0], [0.36, 0.024, 0.024, 0.0]], 3)
	k.skin(r, 18, func(_t: float, h: float) -> Color: return shade(top, top.lightened(0.25), h, -0.2), 0.0)
	# A lantern heart that shows when the petals are out, and a small sleepy face on it.
	k.lump(Vector3(0, 0, -0.28), Vector3(0.112, 0.112, 0.09), MeshKit.glow(belly, 0.5), Color(0, 0, 0, 0), Basis.IDENTITY, 9)
	for s: float in [-1.0, 1.0]:
		k.lump(Vector3(0.04 * s, 0.018, -0.358), Vector3(0.012, 0.02, 0.01), INK, Color(0, 0, 0, 0), Basis.IDENTITY, 5)
		k.lump(Vector3(0.068 * s, -0.018, -0.342), Vector3(0.018, 0.011, 0.01), MeshKit.glow(Color("ff9a8a"), 0.4), Color(0, 0, 0, 0), Basis(Vector3.UP, -0.6 * s), 5)
	smile(k, Vector3(0, -0.02, -0.370), 0.016, 0.008, 0.002, INK, 0.004)
	var petals := 7
	var steps := 7
	for i in petals:
		k.part = (i + 1.0) / (petals + 1.0)
		k.away = Vector3.ZERO
		var turn := Basis(Vector3.BACK, TAU * i / petals)
		var inside := MeshKit.glow(fin if i % 2 else fin.lerp(belly, 0.35), 0.30)
		# The same leaf twice: folded back over the body, and spread out to the front.
		var shut := func(t: float, side: float) -> Vector3:
			var wide := 0.092 * pow(sin(PI * clampf(t * 0.88 + 0.12, 0.0, 1.0)), 0.7)
			return turn * Vector3(side * wide, 0.118 + 0.05 * sin(t * PI) - 0.018 * side * side, -0.23 + t * 0.55)
		var open := func(t: float, side: float) -> Vector3:
			var wide := 0.165 * pow(sin(PI * clampf(t * 0.88 + 0.12, 0.0, 1.0)), 0.7)
			return turn * Vector3(side * wide, 0.09 + t * 0.47, -0.22 - 0.2 * sin(t * PI * 0.7) + 0.1 * t * t - 0.035 * side * side)
		var before := k.verts.size()
		for j in steps:
			for half: float in [-1.0, 0.0]:
				var t0 := float(j) / steps
				var t1 := float(j + 1) / steps
				var p: Array[Vector3] = [shut.call(t0, half), shut.call(t0, half + 1.0), shut.call(t1, half + 1.0), shut.call(t1, half)]
				var q: Array[Vector3] = [open.call(t0, half), open.call(t0, half + 1.0), open.call(t1, half + 1.0), open.call(t1, half)]
				var lift := turn * Vector3(0, 0.004, 0)
				var front := Vector3(0, 0, -0.004)
				# Green outside with a pale rib, pink inside with a light tip.
				var outer := top.lightened(0.10 + 0.16 * t0)
				var inner := inside.lerp(MeshKit.glow(belly, 0.42), 0.5 * t0 * t0)
				for tri: Array in [[0, 1, 2], [0, 2, 3]]:
					var a: int = tri[0]
					var b: int = tri[1]
					var c: int = tri[2]
					k.tri_to(p[a] + lift, p[b] + lift, p[c] + lift, q[a] - front, q[b] - front, q[c] - front, outer)
					k.tri_to(p[a] + lift, p[c] + lift, p[b] + lift, q[a] - front, q[c] - front, q[b] - front, outer)
					k.tri_to(p[a], p[c], p[b], q[a] + front, q[c] + front, q[b] + front, inner)
					k.tri_to(p[a], p[b], p[c], q[a] + front, q[b] + front, q[c] + front, inner)
		k.gloss(before)
	k.part = 0.0
	k.away = Vector3.ZERO
	for i in 4:
		var turn := Basis(Vector3.BACK, i * PI / 2)
		k.web([turn * Vector3(-0.012, 0.03, 0.29), turn * Vector3(0.012, 0.015, 0.36)], [turn * Vector3(-0.02, 0.10, 0.42), turn * Vector3(0.0, 0.125, 0.55), turn * Vector3(0.02, 0.05, 0.57)], top.lightened(0.1), MeshKit.glow(fin, 0.5), 5.0)


## Slices of crystal that don't touch. Nobody knows what holds them together.
static func _prismit(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var plates := [[-0.4, 0.085, 0.05], [-0.28, 0.165, 0.07], [-0.13, 0.215, 0.08], [0.03, 0.195, 0.08], [0.18, 0.135, 0.065], [0.31, 0.085, 0.05], [0.42, 0.04, 0.05]]
	for i in plates.size():
		var p: Array = plates[i]
		var t := float(i) / (plates.size() - 1)
		k.part = (i + 1) * 0.11
		k.away = Vector3(sin(i * 2.4) * 0.11, cos(i * 1.7) * 0.11, (t - 0.45) * 0.5)
		var c := top.lerp(fin, t)
		var turn := i * 0.26
		# A six-sided slice: worn edges, light on its faces.
		for j in 6:
			var a := turn + TAU * j / 6.0
			var b := turn + TAU * (j + 1) / 6.0
			var pa := Vector3(cos(a) * p[1] * 0.8, sin(a) * p[1], p[0])
			var pb := Vector3(cos(b) * p[1] * 0.8, sin(b) * p[1], p[0])
			var f := Vector3(0, 0, -p[2] * 0.5)
			var small := Vector3(0.74, 0.74, 1)
			var facet := c.lightened(0.24) if j % 3 == 0 else c.darkened(0.12 * (j % 2))
			var from := k.verts.size()
			k.quad_out(pa * small + f, pb * small + f, pb, pa, facet, Vector3(0, 0, p[0]))
			k.quad_out(pa, pb, pb * small - f, pa * small - f, facet.darkened(0.12), Vector3(0, 0, p[0]))
			k.gloss(from)
			var shine := MeshKit.glow(belly.lerp(fin, t), 0.6)
			var core := MeshKit.glow(belly.lightened(0.4), 0.95)
			for way: float in [1.0, -1.0]:
				var mid := Vector3(0, 0, p[0]) + f * way * 1.02
				k.fin(mid, pa * small * Vector3(0.45, 0.45, 1) + f * way * 1.02, pb * small * Vector3(0.45, 0.45, 1) + f * way * 1.02, core)
				k.fin(pa * small * Vector3(0.45, 0.45, 1) + f * way, pa * small + f * way, pb * small + f * way, shine)
				k.fin(pa * small * Vector3(0.45, 0.45, 1) + f * way, pb * small + f * way, pb * small * Vector3(0.45, 0.45, 1) + f * way, shine)
	# Loose splinters for fins, four around the middle and three at the end.
	for i in 7:
		var tail := i >= 4
		var a := (i * PI / 2 + PI / 4) if not tail else (i * TAU / 3.0 + PI / 2)
		var dir := Vector3(cos(a), sin(a), 0)
		var root := dir * (0.25 if not tail else 0.07) + Vector3(0, 0, -0.08 if not tail else 0.46)
		var tip := dir * (0.45 if not tail else 0.21) + Vector3(0, 0, 0.13 if not tail else 0.6)
		k.part = 0.08 + i * 0.13
		k.away = dir * (0.24 if not tail else 0.14) + Vector3(0, 0, 0.06 if not tail else 0.24)
		var from := k.verts.size()
		k.rod(root, root.lerp(tip, 0.35), 0.006, 0.038, 5, fin.lightened(0.15))
		k.rod(root.lerp(tip, 0.35), tip, 0.038, 0.002, 5, MeshKit.glow(fin.lightened(0.25), 0.4))
		k.gloss(from)
	# One eye, straight ahead.
	k.part = 0.11
	k.away = Vector3(0, 0, -0.23)
	k.one_eye(Vector3(0, 0, -0.415), Vector3(0, 0, -1), 0.070, Color("fff2a8"), 0.7)


## A string of beads that likes to be apart.
static func _beadle(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var n := 9
	for i in n:
		var t := float(i) / (n - 1)
		var z := -0.39 + t * 0.81
		var big := lerpf(0.082, 0.030, t) * (1.25 if i == 0 else 1.0)
		k.part = (i + 1.0) / (n + 1.0)
		var d := Vector3(sin(i * 2.4), cos(i * 3.1) * 0.75, sin(i * 1.3 + 1.0)).normalized()
		k.away = d * (0.45 + 0.3 * ((i * 7) % 3) / 2.0) if i else Vector3(0, 0.05, -0.2)
		var at := Vector3(0, 0.012 * sin(i * 1.4), z)
		# Half shell, half light: every bead is a tiny lamp with a lid.
		k.lump(at, Vector3.ONE * big * 0.92, MeshKit.glow(belly.lerp(fin, t), 0.8), Color(0, 0, 0, 0), Basis.IDENTITY, 8)
		k.lump(at + Vector3(0, big * 0.30, 0), Vector3(big * 1.06, big * 0.78, big * 1.06), top.lightened(0.05 + 0.16 * (i % 2)), top.darkened(0.2), Basis.IDENTITY, 8)
		k.lump(at + Vector3(0, big * 1.07, 0), Vector3.ONE * big * 0.2, top.lightened(0.35), Color(0, 0, 0, 0), Basis.IDENTITY, 5)
		k.webs([at + Vector3(big * 0.88, 0, -big * 0.35), at + Vector3(big * 0.88, -big * 0.1, big * 0.4)], [at + Vector3(big * 2.1, big * 0.2, big * 0.2), at + Vector3(big * 2.5, -big * 0.2, big * 1.1), at + Vector3(big * 1.6, -big * 0.3, big * 1.3)], top.lightened(0.1), MeshKit.glow(fin, 0.5), 4.0, Vector3.ZERO, 7, 4)
		if i == 0:
			# Eyes on stalks, only on the first one.
			for s: float in [-1.0, 1.0]:
				k.tube([at + Vector3(0.036 * s, 0.075, -0.045), at + Vector3(0.056 * s, 0.12, -0.075), at + Vector3(0.066 * s, 0.155, -0.085)], [0.017, 0.013, 0.013], top.lightened(0.15), 7)
				k.one_eye(at + Vector3(0.069 * s, 0.17, -0.09), Vector3(0.45 * s, 0.1, -1), 0.046, Color("fff0a0"), 0.5)
			smile(k, at + Vector3(0, -0.035, -big * 0.93), 0.024, 0.012, 0.01, top.darkened(0.4), 0.005)
	k.part = 0.95
	k.away = Vector3(0, 0.1, 0.5)
	k.web([Vector3(0, 0.012, 0.44), Vector3(0, -0.012, 0.44)], [Vector3(0, 0.105, 0.56), Vector3(0, 0.03, 0.555), Vector3(0, -0.03, 0.555), Vector3(0, -0.105, 0.56)], top, MeshKit.glow(fin, 0.6), 7.0)


## A little paper lantern. Scared, it puffs up and lights.
static func _lampion(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var ribs := 10
	var rows := 8
	var at := func(a: float, t: float, puff: float) -> Vector3:
		var round_ := pow(sin(PI * clampf(t, 0.0, 1.0)), 0.8)
		return Vector3(cos(a) * (0.085 + 0.14 * round_ + puff * 0.2 * round_), (0.5 - t) * (0.50 - 0.04 * puff), sin(a) * (0.085 + 0.14 * round_ + puff * 0.2 * round_))
	for i in ribs:
		k.part = 0.5
		k.away = Vector3.ZERO
		var a0 := TAU * i / ribs
		var a1 := TAU * (i + 1) / ribs
		var mid := (a0 + a1) * 0.5
		for j in rows:
			var t0 := float(j) / rows
			var t1 := float(j + 1) / rows
			# Warm in the middle where the flame is, red towards the rims.
			var warm := pow(sin(PI * (t0 + t1) * 0.5), 1.5)
			var paper := MeshKit.glow(fin.lerp(belly, warm).lerp(belly.lightened(0.3), 0.35 * (i % 2)), lerpf(0.26, 0.5, warm))
			var p: Vector3 = at.call(a0, t0, 0.0)
			var q: Vector3 = at.call(a1, t0, 0.0)
			var u: Vector3 = at.call(a1, t1, 0.0)
			var v: Vector3 = at.call(a0, t1, 0.0)
			var p2: Vector3 = at.call(a0, t0, 1.0)
			var q2: Vector3 = at.call(a1, t0, 1.0)
			var u2: Vector3 = at.call(a1, t1, 1.0)
			var v2: Vector3 = at.call(a0, t1, 1.0)
			# Folded in between the ribs, like paper.
			var fold := Vector3(cos(mid), 0, sin(mid)) * -0.02
			var m0 := (p + q) * 0.5 + fold
			var m1 := (u + v) * 0.5 + fold
			var m02 := (p2 + q2) * 0.5
			var m12 := (u2 + v2) * 0.5
			for tri: Array in [[p, m0, m1, p2, m02, m12], [p, m1, v, p2, m12, v2], [m0, q, u, m02, q2, u2], [m0, u, m1, m02, u2, m12]]:
				k.tri_to(tri[0], tri[1], tri[2], tri[3], tri[4], tri[5], paper)
				k.tri_to(tri[0], tri[2], tri[1], tri[3], tri[5], tri[4], paper)
			# The rib itself.
			var side := Vector3(-sin(a0), 0, cos(a0)) * 0.009
			var out := Vector3(cos(a0), 0, sin(a0)) * 0.007
			for flip: Array in [[p - side + out, p + side + out, v + side + out], [p - side + out, v + side + out, v - side + out]]:
				var go: Array = flip.map(func(x: Vector3) -> Vector3: return x + (p2 - p if x.distance_to(p) < x.distance_to(v) else v2 - v))
				k.tri_to(flip[0], flip[1], flip[2], go[0], go[1], go[2], top)
				k.tri_to(flip[0], flip[2], flip[1], go[0], go[2], go[1], top)
	k.part = 0.0
	k.away = Vector3.ZERO
	k.lump(Vector3(0, 0.255, 0), Vector3(0.108, 0.042, 0.108), top.lightened(0.08), top.darkened(0.2), Basis.IDENTITY, 8)
	k.lump(Vector3(0, -0.255, 0), Vector3(0.108, 0.042, 0.108), top, top.darkened(0.25), Basis.IDENTITY, 8)
	# Two eyes on top looking where it goes, and tassels it swims with.
	for s: float in [-1.0, 1.0]:
		k.tube([Vector3(0.035 * s, 0.275, -0.02), Vector3(0.062 * s, 0.33, -0.045), Vector3(0.076 * s, 0.375, -0.06)], [0.02, 0.016, 0.016], top.lightened(0.08), 7)
		k.one_eye(Vector3(0.081 * s, 0.400, -0.068), Vector3(0.4 * s, 0.1, -1), 0.062, Color("fff0a0"), 0.5)
	for i in 5:
		var a := TAU * i / 5.0
		var out := Vector3(cos(a), 0, sin(a))
		var across := Vector3(-sin(a), 0, cos(a))
		var root := out * 0.055 + Vector3(0, -0.285, 0)
		k.streamer([root, root + out * 0.022 + Vector3(0, -0.09, 0.012), root + out * 0.038 + Vector3(0, -0.17, 0.045), root + out * 0.05 + Vector3(0, -0.23, 0.095)], [0.032, 0.05, 0.05, 0.02], across, top.lightened(0.1), MeshKit.glow(fin, 0.6), 3.0)
	k.webs([Vector3(0.215, 0.045, -0.04), Vector3(0.215, -0.045, -0.01)], [Vector3(0.32, 0.085, 0.04), Vector3(0.38, 0.0, 0.11), Vector3(0.30, -0.07, 0.10)], top.lightened(0.1), MeshKit.glow(fin, 0.5), 6.0)


## Drawn in light, with copies of itself trailing behind.
static func _echo(k: FishKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var line := func(points: Array, closed: bool, wide: float, c: Color, off: Vector3, small: float) -> void:
		var path: Array = []
		var radii: Array = []
		for i in points.size() + (1 if closed else 0):
			path.append((points[i % points.size()] as Vector3) * small + off)
			radii.append(wide)
		k.tube(path, radii, c, 5)
	# Its outline from the side, its ribs, and one ring around the middle.
	var side: Array = []
	var corners := [Vector3(0, 0, -0.5), Vector3(0, 0.11, -0.37), Vector3(0, 0.185, -0.14), Vector3(0, 0.145, 0.08), Vector3(0, 0.05, 0.27), Vector3(0, 0.215, 0.47), Vector3(0, 0.02, 0.385), Vector3(0, -0.175, 0.47), Vector3(0, -0.04, 0.27), Vector3(0, -0.125, 0.07), Vector3(0, -0.155, -0.15), Vector3(0, -0.09, -0.38)]
	for i in corners.size():
		for step in 2:
			var a: Vector3 = corners[posmod(i - 1, corners.size())]
			var b: Vector3 = corners[i]
			var c: Vector3 = corners[(i + 1) % corners.size()]
			var d: Vector3 = corners[(i + 2) % corners.size()]
			side.append(b if i in [5, 7] and step == 0 else b.cubic_interpolate(c, a, d, step * 0.5))
	for e in 3:
		k.part = 0.2 + e * 0.25
		k.away = Vector3(0.1 * sin(e * 2.1), 0.12 * sin(e * 1.4), 0.36 * e)
		var fade := 1.0 - e * 0.36
		var c := MeshKit.glow(belly.lerp(fin, e / 2.0), 0.55 * fade * fade)
		var off := Vector3(0, 0, 0.035 * e)
		var size := 1.0 - e * 0.07
		line.call(side, true, 0.0085 * fade, c, off, size)
		for z: Array in ([[-0.24, 0.158, 0.105], [-0.04, 0.17, 0.12], [0.16, 0.095, 0.065]] if e == 0 else []):
			var ring := []
			for i in 14:
				var a := TAU * i / 14.0
				ring.append(Vector3(cos(a) * z[2], sin(a) * z[1] + 0.01, z[0]))
			line.call(ring, true, 0.0055 * fade, c, off, size)
		# Wings of thin light between two lines.
		var veil := MeshKit.glow(fin.lerp(top, 0.35 + 0.15 * e), 0.30 * fade)
		for s: float in ([-1.0, 1.0] if e == 0 else []):
			var wing: Array = [Vector3(0.105 * s, 0.0, -0.18), Vector3(0.27 * s, 0.075, -0.04), Vector3(0.42 * s, 0.09, 0.17), Vector3(0.28 * s, 0.03, 0.13), Vector3(0.105 * s, 0.0, 0.04)]
			line.call(wing, false, 0.0075 * fade, c, off, size)
			k.web([wing[0], (wing[0] + wing[4]) * 0.5, wing[4]], [wing[1], wing[2], wing[3]], veil, c, 6.0, true, Vector3.ZERO, 8, 4)
		if e == 0:
			k.web([Vector3(0, 0.048, 0.28), Vector3(0, 0.0, 0.30), Vector3(0, -0.038, 0.28)], [Vector3(0, 0.205, 0.46), Vector3(0, 0.02, 0.378), Vector3(0, -0.165, 0.46)], veil, c, 8.0)
	# Only the real one has a heart and eyes.
	k.part = 0.05
	k.away = Vector3.ZERO
	k.lump(Vector3(0, 0.01, -0.1), Vector3(0.05, 0.062, 0.085), MeshKit.glow(belly.lerp(fin, 0.4), 0.45), Color(0, 0, 0, 0), Basis.IDENTITY, 7)
	k.lump(Vector3(0, 0.01, -0.1), Vector3(0.026, 0.034, 0.10), MeshKit.glow(Color.WHITE, 1.0), Color(0, 0, 0, 0), Basis.IDENTITY, 6)
	k.eyes(Vector3(0.056, 0.05, -0.355), Vector3(1, 0.15, -0.6), 0.040, Color("dff8ff"), 0.9)
