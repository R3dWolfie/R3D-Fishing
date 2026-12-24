class_name FishMesh
## Builds each species once. Fish are 1 unit long, nose toward -Z.
## They're seen small and at 300 lines, so what counts is the outline, the eyes and
## a pattern you can tell apart from across the bay.

const DARK := Color("17121f")

static var _cache := {}


static func get_mesh(species: int) -> ArrayMesh:
	if not _cache.has(species):
		_cache[species] = _build(species)
	return _cache[species]


## Sets how a mesh with the fish shader moves: sway, flapping wings, turning petals.
static func animate(mi: GeometryInstance3D, species: int) -> void:
	var s := FishDB.get_species(species)
	mi.set_instance_shader_parameter("swim_amount", s.get("sway", 0.1))
	mi.set_instance_shader_parameter("flap", s.get("flap", 0.0))
	mi.set_instance_shader_parameter("spin", s.get("spin", 0.0))


## For fish in a tank or on a shelf: now and then they show what they can do.
static func show_off(mi: GeometryInstance3D, species: int, t: float) -> void:
	if FishDB.get_species(species).has("act"):
		mi.set_instance_shader_parameter("split", smoothstep(0.55, 0.95, sin(t * 0.45 + species)) * 0.7)


# ------------------------------------------------------------------ parts

## Puts extra rings between the given ones, along a smooth curve.
static func smooth(rings: Array, steps: int) -> Array:
	var out := []
	for i in rings.size() - 1:
		var a: Array = rings[maxi(i - 1, 0)]
		var b: Array = rings[i]
		var c: Array = rings[i + 1]
		var d: Array = rings[mini(i + 2, rings.size() - 1)]
		for s in steps:
			var t := float(s) / steps
			var ring := []
			for k in 4:
				ring.append(cubic_interpolate(b[k], c[k], a[k], d[k], t) if k else lerpf(b[k], c[k], t))
			ring[1] = maxf(ring[1], 0.004)
			ring[2] = maxf(ring[2], 0.004)
			out.append(ring)
	out.append(rings[-1])
	return out


## A body from rings [z, half height, half width, y]. `paint` gets how far along it is
## (0 nose, 1 tail) and how high up (-1 belly, 1 back), and gives a colour.
static func skin(k: MeshKit, rings: Array, sides: int, paint: Callable) -> void:
	var loops: Array = []
	for r: Array in rings:
		var loop: Array[Vector3] = []
		for s in sides:
			var a := TAU * (s + 0.5) / sides - PI / 2
			loop.append(Vector3(cos(a) * r[2], sin(a) * r[1] + r[3], r[0]))
		loops.append(loop)
	var first: float = rings[0][0]
	var last: float = rings[-1][0]
	for i in rings.size() - 1:
		var inside := Vector3(0, (rings[i][3] + rings[i + 1][3]) * 0.5, (rings[i][0] + rings[i + 1][0]) * 0.5)
		for s in sides:
			var n := (s + 1) % sides
			var c: Color = paint.call(((rings[i][0] + rings[i + 1][0]) * 0.5 - first) / (last - first), sin(TAU * (s + 1.0) / sides - PI / 2))
			k.quad_out(loops[i][s], loops[i][n], loops[i + 1][n], loops[i + 1][s], c, inside)
	for end: int in [0, rings.size() - 1]:
		var mid := Vector3(0, rings[end][3], rings[end][0])
		var other := Vector3(0, 0, (first + last) * 0.5)
		for s in sides:
			k.tri_out(mid, loops[end][s], loops[end][(s + 1) % sides], paint.call(float(end > 0), 0.2), other)


## A point on that body: `z` along it, `a` the angle (0 is the side, PI/2 the back).
static func on_skin(rings: Array, z: float, a: float, lift := 0.004) -> Vector3:
	for i in rings.size() - 1:
		if z <= rings[i + 1][0] or i == rings.size() - 2:
			var t := clampf((z - rings[i][0]) / maxf(rings[i + 1][0] - rings[i][0], 0.0001), 0.0, 1.0)
			return Vector3(cos(a) * (lerpf(rings[i][2], rings[i + 1][2], t) + lift), sin(a) * (lerpf(rings[i][1], rings[i + 1][1], t) + lift) + lerpf(rings[i][3], rings[i + 1][3], t), z)
	return Vector3.ZERO


## A big round eye: rim, coloured ring, pupil and a glint.
static func eye(k: MeshKit, at: Vector3, out: Vector3, r: float, iris: Color, rim := Color("f6f1e4"), shine := 0.35, slit := false) -> void:
	for s: float in [-1.0, 1.0]:
		var p := Vector3(at.x * s, at.y, at.z)
		var o := Vector3(out.x * s, out.y, out.z).normalized()
		k.rod(p - o * r * 0.7, p + o * r * 0.2, r * 1.02, r * 0.98, 10, rim)
		k.rod(p + o * r * 0.2, p + o * r * 0.36, r * 0.84, r * 0.72, 10, MeshKit.glow(iris, shine))
		k.rod(p + o * r * 0.36, p + o * r * 0.39, r * 0.52, r * 0.5, 8, MeshKit.glow(iris.lightened(0.3), shine))
		if slit:
			k.box(p + o * r * 0.42, Vector3(r * 0.14, r * 0.8, r * 0.3), DARK, Basis.looking_at(o) * Basis(Vector3.UP, PI / 2))
		else:
			k.rod(p + o * r * 0.39, p + o * r * 0.46, r * 0.4, r * 0.34, 8, DARK)
		k.box(p + o * r * 0.46 + Vector3(0, r * 0.26, -r * 0.2), Vector3.ONE * r * 0.2, MeshKit.glow(Color.WHITE, 0.5))


static func _curve(a: Vector3, m: Vector3, b: Vector3, t: float) -> Vector3:
	return a.lerp(m, t).lerp(m.lerp(b, t), t)


## A swept fin from the edge a-b on the body out to a tip. `bend` pulls it into a curve,
## `edge` colours its front.
static func blade(k: MeshKit, a: Vector3, b: Vector3, tip: Vector3, bend: Vector3, col: Color, edge: Color, steps := 5) -> void:
	var ma := (a + tip) * 0.5 + bend
	var mb := (b + tip) * 0.5 + bend * 0.45
	for i in steps:
		var t0 := float(i) / steps
		var t1 := float(i + 1) / steps
		var f0 := _curve(a, ma, tip, t0)
		var f1 := _curve(a, ma, tip, t1)
		var r0 := _curve(b, mb, tip, t0)
		var r1 := _curve(b, mb, tip, t1)
		var e0 := f0.lerp(r0, 0.2)
		var e1 := f1.lerp(r1, 0.2)
		k.fin(f0, f1, e1, edge)
		k.fin(f0, e1, e0, edge)
		var c := col.darkened(0.07 * (i % 2))
		k.fin(e0, e1, r1, c)
		k.fin(e0, r1, r0, c)


## The same on both sides.
static func blades(k: MeshKit, a: Vector3, b: Vector3, tip: Vector3, bend: Vector3, col: Color, edge: Color, steps := 5) -> void:
	var m := Vector3(-1, 1, 1)
	blade(k, a, b, tip, bend, col, edge, steps)
	blade(k, a * m, b * m, tip * m, bend * m, col, edge, steps)


## A line of light over the skin, through points [z, angle].
static func vein(k: MeshKit, rings: Array, points: Array, wide: float, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		for i in points.size() - 1:
			var m := Vector3(s, 1, 1)
			var p := on_skin(rings, points[i][0], points[i][1], 0.006) * m
			var q := on_skin(rings, points[i + 1][0], points[i + 1][1], 0.006) * m
			var across := (q - p).cross(Vector3(p.x, p.y, 0)).normalized() * wide
			k.fin(p - across, q - across, q + across, col)
			k.fin(p - across, q + across, p + across, col)


## Flat round spots lying on the skin.
static func dots(k: MeshKit, rings: Array, points: Array, size: float, col: Color) -> void:
	for s: float in [-1.0, 1.0]:
		for p: Array in points:
			var at := on_skin(rings, p[0], p[1], 0.0)
			var u := on_skin(rings, p[0], p[1] + 0.1, 0.0) - on_skin(rings, p[0], p[1] - 0.1, 0.0)
			var v := on_skin(rings, p[0] + 0.02, p[1], 0.0) - on_skin(rings, p[0] - 0.02, p[1], 0.0)
			var n := u.cross(v).normalized()
			if n.dot(Vector3(at.x, at.y, 0)) < 0.0:
				n = -n
			var m := Vector3(s, 1, 1)
			k.rod((at - n * size * 0.3) * m, (at + n * size * 0.16) * m, size * 0.62, size * 0.5, 7, col)


## A round spot on both faces of a blade, `t` of the way to the tip. Takes what the
## blade was made with. Spots is [radius, colour] from the biggest to the smallest.
static func blade_spot(k: MeshKit, a: Vector3, b: Vector3, tip: Vector3, bend: Vector3, t: float, spots: Array) -> void:
	for s: float in [-1.0, 1.0]:
		var m := Vector3(s, 1, 1)
		var lead := _curve(a, (a + tip) * 0.5 + bend, tip, t)
		var trail := _curve(b, (b + tip) * 0.5 + bend * 0.45, tip, t)
		var along := _curve(a, (a + tip) * 0.5 + bend, tip, t + 0.05) - lead
		var n := along.cross(trail - lead).normalized()
		var mid := lead.lerp(trail, 0.55)
		for i in spots.size():
			var out := 0.004 + 0.003 * i
			k.rod((mid - n * out) * m, (mid + n * out) * m, spots[i][0], spots[i][0], 8, spots[i][1])


# ------------------------------------------------------------------ species

static func _build(species: int) -> ArrayMesh:
	var s := FishDB.get_species(species)
	var top: Color = s.top
	var belly: Color = s.belly
	var fin: Color = s.fin
	var kit := MeshKit.new()
	if s.has("model"):
		return ModModel.build(s.model)
	if s.has("isle"):
		IsleFish.shape(kit, s)
		return kit.commit()
	if s.has("zone"):
		DeepFish.shape(kit, s)
		return kit.commit()
	if s.has("shade"):
		CrumpetFish.shape(kit, s)
		return kit.commit()
	match int(s.get("body", species)):
		0: _sprat(kit, top, belly, fin)
		1: _butterbelly(kit, top, belly, fin)
		2: _grumpfish(kit, top, belly, fin)
		3: _eel(kit, top, belly, fin)
		4: _gob(kit, top, belly, fin)
		5: _moonjaw(kit, top, belly, fin)
		6: _loach(kit, top, belly, fin)
		7: _twain(kit, top, belly, fin)
		8: _nightbloom(kit, top, belly, fin)
		9: _prismit(kit, top, belly, fin)
		10: _beadle(kit, top, belly, fin)
		11: _lampion(kit, top, belly, fin)
		12: _echo(kit, top, belly, fin)
	return kit.commit()


## Slim and silver, with a line of light down its side.
static func _sprat(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := smooth([[-0.5, 0.025, 0.02, 0.0], [-0.4, 0.095, 0.062, 0.0], [-0.22, 0.135, 0.085, 0.0], [0.05, 0.115, 0.07, 0.0], [0.25, 0.055, 0.032, 0.0], [0.36, 0.03, 0.014, 0.0]], 2)
	skin(k, r, 8, func(t: float, h: float) -> Color:
		return top.darkened(0.18) if h > 0.75 else (top if h > 0.1 else (belly if h < -0.3 or t < 0.12 else top.lerp(belly, 0.5))))
	vein(k, r, [[-0.2, 0.12], [0.0, 0.1], [0.2, 0.05], [0.34, 0.0]], 0.012, MeshKit.glow(Color("7ff0ff"), 0.7))
	for s: float in [-1.0, 1.0]:
		blade(k, Vector3(0, 0.02 * s, 0.31), Vector3(0, 0.0, 0.37), Vector3(0, 0.2 * s, 0.52), Vector3(0, 0.02 * s, -0.03), fin, fin.lightened(0.35), 3)
	blade(k, Vector3(0, 0.125, -0.14), Vector3(0, 0.11, 0.06), Vector3(0, 0.27, 0.12), Vector3(0, 0.04, -0.03), fin, fin.lightened(0.35), 3)
	blade(k, Vector3(0, -0.11, 0.0), Vector3(0, -0.07, 0.14), Vector3(0, -0.19, 0.17), Vector3.ZERO, fin, fin.lightened(0.35), 2)
	blades(k, Vector3(0.07, -0.03, -0.2), Vector3(0.07, -0.05, -0.13), Vector3(0.21, -0.1, -0.02), Vector3(0.03, 0.02, -0.02), fin, fin.lightened(0.35), 3)
	eye(k, Vector3(0.058, 0.03, -0.34), Vector3(1, 0.1, -0.35), 0.06, Color("ffd45c"))


## A golden plate with butterfly wings.
static func _butterbelly(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := smooth([[-0.5, 0.035, 0.03, -0.03], [-0.43, 0.1, 0.07, -0.02], [-0.28, 0.27, 0.13, 0.0], [-0.04, 0.35, 0.155, 0.0], [0.15, 0.24, 0.11, 0.0], [0.28, 0.08, 0.045, 0.0], [0.33, 0.05, 0.025, 0.0]], 2)
	var band := fin.lightened(0.1)
	skin(k, r, 10, func(t: float, h: float) -> Color:
		if (t > 0.28 and t < 0.37) or (t > 0.6 and t < 0.7):
			return band if h > -0.7 else band.lightened(0.2)
		return top.lightened(0.12) if h > 0.8 else (top if h > -0.35 else belly))
	k.rod(Vector3(0, -0.035, -0.49), Vector3(0, -0.045, -0.56), 0.032, 0.022, 7, band)
	# Wings with an eye spot, held out like a butterfly's.
	var pale := Color("fff3c4")
	blades(k, Vector3(0.12, 0.1, -0.16), Vector3(0.13, -0.02, 0.1), Vector3(0.52, 0.27, 0.16), Vector3(0.05, 0.1, -0.1), top.lightened(0.1), pale, 5)
	blades(k, Vector3(0.13, -0.04, -0.06), Vector3(0.1, -0.1, 0.12), Vector3(0.42, -0.2, 0.24), Vector3(0.05, -0.04, -0.04), band, pale, 4)
	blade_spot(k, Vector3(0.12, 0.1, -0.16), Vector3(0.13, -0.02, 0.1), Vector3(0.52, 0.27, 0.16), Vector3(0.05, 0.1, -0.1), 0.42, [[0.062, DARK], [0.036, MeshKit.glow(Color("6fd6ff"), 0.6)]])
	# Streamers above and below.
	blade(k, Vector3(0, 0.33, -0.16), Vector3(0, 0.22, 0.14), Vector3(0, 0.46, 0.56), Vector3(0, 0.16, -0.08), band, pale, 6)
	blade(k, Vector3(0, -0.34, -0.1), Vector3(0, -0.22, 0.14), Vector3(0, -0.42, 0.5), Vector3(0, -0.14, -0.06), band, pale, 6)
	for s: float in [-1.0, 1.0]:
		blade(k, Vector3(0, 0.04 * s, 0.31), Vector3(0, 0.0, 0.36), Vector3(0, 0.2 * s, 0.5), Vector3(0, 0.05 * s, 0.0), top, pale, 4)
	eye(k, Vector3(0.095, 0.06, -0.335), Vector3(1, 0.12, -0.5), 0.085, Color("3fb6d8"))


## Underbite, eyebrows, and a crown of spikes.
static func _grumpfish(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := smooth([[-0.46, 0.12, 0.15, 0.0], [-0.36, 0.24, 0.23, 0.02], [-0.12, 0.31, 0.275, 0.02], [0.1, 0.25, 0.2, 0.02], [0.25, 0.12, 0.085, 0.02], [0.34, 0.065, 0.04, 0.02]], 2)
	skin(k, r, 10, func(t: float, h: float) -> Color:
		if h < -0.45:
			return belly
		return top.darkened(0.2) if fposmod(t * 5.0 + h * 0.9, 1.0) < 0.32 else top.lightened(0.05 * h))
	# The jaw juts out further than the rest of the face, with two tusks.
	k.blob(Vector3(0, -0.16, -0.43), Vector3(0.21, 0.09, 0.14), belly.darkened(0.06), 5, 10)
	k.box(Vector3(0, -0.085, -0.49), Vector3(0.29, 0.03, 0.12), Color("3a1620"))
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(0.115 * s, -0.1, -0.53), Vector3(0.125 * s, 0.05, -0.55), 0.03, 0.004, 6, Color("fff6e0"))
		k.rod(Vector3(0.045 * s, -0.1, -0.555), Vector3(0.045 * s, -0.03, -0.565), 0.018, 0.004, 5, Color("fff6e0"))
	var gold := Color("f2c063")
	for i in 6:
		var z := -0.3 + i * 0.1
		var base := on_skin(r, z, PI / 2, -0.02)
		blade(k, base + Vector3(0, 0, -0.035), base + Vector3(0, 0, 0.07), base + Vector3(0, 0.25 - absf(i - 1.5) * 0.035, 0.13), Vector3(0, 0.03, -0.04), fin, gold, 3)
	for s: float in [-1.0, 1.0]:
		blade(k, Vector3(0, 0.02 + 0.05 * s, 0.31), Vector3(0, 0.02, 0.37), Vector3(0, 0.02 + 0.24 * s, 0.5), Vector3(0, 0.06 * s, 0.01), fin, gold, 4)
		# Fans at the sides.
		for i in 4:
			var a := -0.5 + i * 0.35
			blade(k, Vector3(0.24 * s, -0.02 - 0.045 * i, -0.12 + 0.02 * i), Vector3(0.24 * s, -0.07 - 0.045 * i, -0.1 + 0.02 * i), Vector3((0.36 + 0.08 * cos(a)) * s, 0.06 - 0.12 * i, 0.16 - 0.015 * i), Vector3(0.05 * s, 0.01, -0.03), fin.lightened(0.06 * i), gold, 3)
	eye(k, Vector3(0.175, 0.12, -0.335), Vector3(0.85, 0.15, -0.75), 0.085, Color("ffb52e"))
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(0.055 * s, 0.15, -0.43), Vector3(0.245 * s, 0.255, -0.31), 0.034, 0.026, 6, fin.darkened(0.2))


## A ribbon that never ends.
static func _eel(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := [[-0.5, 0.018, 0.016, 0.0], [-0.485, 0.036, 0.032, 0.0], [-0.455, 0.047, 0.044, 0.0], [-0.41, 0.045, 0.042, 0.0]]
	for i in 18:
		var t := i / 17.0
		r.append([-0.38 + t * 0.86, lerpf(0.041, 0.008, t * t), lerpf(0.036, 0.006, t * t), 0.0])
	skin(k, r, 8, func(t: float, h: float) -> Color:
		if h < -0.4:
			return belly
		return Color("9adf6e") if fposmod(t * 11.0, 1.0) < 0.34 else top.lightened(0.1 * maxf(h, 0.0)))
	# One long fin above, a shorter one below, wavy along the edge.
	var light := Color("c8f08a")
	for i in 22:
		var z0 := -0.36 + i * 0.039
		var z1 := z0 + 0.039
		var h0 := (0.055 + 0.018 * sin(i * 1.5)) * (1.0 - 0.45 * i / 22.0)
		var h1 := (0.055 + 0.018 * sin((i + 1) * 1.5)) * (1.0 - 0.45 * (i + 1) / 22.0)
		var b0 := on_skin(r, z0, PI / 2, -0.004)
		var b1 := on_skin(r, z1, PI / 2, -0.004)
		for part: Array in [[0.0, 0.72, fin if i % 2 else fin.lightened(0.08)], [0.72, 1.0, light]]:
			var p := b0 + Vector3(0, h0 * part[0], 0)
			var q := b1 + Vector3(0, h1 * part[0], 0)
			k.fin(p, q, b1 + Vector3(0, h1 * part[1], 0), part[2])
			k.fin(p, b1 + Vector3(0, h1 * part[1], 0), b0 + Vector3(0, h0 * part[1], 0), part[2])
		if i > 8:
			var u0 := on_skin(r, z0, -PI / 2, -0.004)
			var u1 := on_skin(r, z1, -PI / 2, -0.004)
			k.fin(u0, u1, u1 - Vector3(0, h1 * 0.6, 0), fin)
			k.fin(u0, u1 - Vector3(0, h1 * 0.6, 0), u0 - Vector3(0, h0 * 0.6, 0), fin)
	var spots := []
	for i in 9:
		spots.append([-0.34 + i * 0.08, 0.15])
	dots(k, r, spots, 0.013, MeshKit.glow(Color("e8ff9a"), 0.8))
	blades(k, Vector3(0.036, -0.01, -0.39), Vector3(0.034, -0.015, -0.35), Vector3(0.11, -0.03, -0.31), Vector3(0.01, 0.01, -0.01), fin, light, 3)
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(0.012 * s, -0.01, -0.5), Vector3(0.05 * s, -0.035, -0.545), 0.005, 0.002, 4, light)
	eye(k, Vector3(0.033, 0.02, -0.452), Vector3(1, 0.3, -0.55), 0.023, Color("ffcf45"))


## All mouth, with a lamp to read by.
static func _gob(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := smooth([[-0.36, 0.25, 0.27, 0.05], [-0.2, 0.31, 0.32, 0.03], [0.04, 0.28, 0.25, 0.01], [0.22, 0.13, 0.11, 0.0], [0.35, 0.06, 0.04, 0.0]], 2)
	skin(k, r, 10, func(t: float, h: float) -> Color:
		return belly if h < -0.5 else (top.lightened(0.1) if h > 0.8 else (top.darkened(0.14) if fposmod(t * 4.0 + h, 1.0) < 0.3 else top)))
	# Upper lip, a dark throat that glows a little, and a lower jaw hanging open.
	k.blob(Vector3(0, 0.14, -0.36), Vector3(0.26, 0.11, 0.12), top, 5, 10)
	k.blob(Vector3(0, -0.02, -0.33), Vector3(0.2, 0.14, 0.08), MeshKit.glow(Color("6b2a6e"), 0.25), 5, 9)
	k.blob(Vector3(0, -0.2, -0.38), Vector3(0.25, 0.085, 0.17), belly, 5, 10)
	var tooth := Color("f3f0dc")
	for i in 6:
		var a := -0.95 + i * 0.38
		k.rod(Vector3(sin(a) * 0.2, -0.16, -0.37 - cos(a) * 0.14), Vector3(sin(a) * 0.19, -0.02 - 0.03 * (i % 2), -0.38 - cos(a) * 0.14), 0.02, 0.003, 5, tooth)
		if i < 5:
			var b := a + 0.19
			k.rod(Vector3(sin(b) * 0.2, 0.09, -0.36 - cos(b) * 0.09), Vector3(sin(b) * 0.19, -0.015, -0.37 - cos(b) * 0.1), 0.017, 0.003, 5, tooth)
	# The lamp on its stalk.
	var light := MeshKit.glow(Color("7dffcf"), 1.0)
	var stalk := [Vector3(0, 0.28, -0.16), Vector3(0, 0.47, -0.24), Vector3(0, 0.56, -0.42), Vector3(0, 0.5, -0.6)]
	for i in 3:
		k.rod(stalk[i], stalk[i + 1], 0.02 - i * 0.004, 0.016 - i * 0.004, 5, top.lightened(0.12))
	k.blob(Vector3(0, 0.43, -0.62), Vector3.ONE * 0.075, light, 5, 8)
	for i in 3:
		blade(k, Vector3(0, 0.49, -0.6), Vector3(0, 0.48, -0.58), Vector3(sin(i * TAU / 3.0) * 0.09, 0.36, -0.62 + cos(i * TAU / 3.0) * 0.09), Vector3.ZERO, light, light, 2)
	var freckles := []
	for i in 7:
		freckles.append([-0.18 + i * 0.06, 0.1 + 0.5 * sin(i * 2.3)])
	dots(k, r, freckles, 0.024, MeshKit.glow(Color("7dffcf"), 0.7))
	var teal := Color("5fd0b8")
	for s: float in [-1.0, 1.0]:
		blade(k, Vector3(0, 0.04 * s, 0.32), Vector3(0, 0.0, 0.38), Vector3(0, 0.22 * s, 0.52), Vector3(0, 0.06 * s, 0.0), fin, teal, 4)
	blade(k, Vector3(0, 0.29, -0.06), Vector3(0, 0.2, 0.16), Vector3(0, 0.46, 0.22), Vector3(0, 0.07, -0.04), fin, teal, 4)
	blades(k, Vector3(0.28, -0.08, -0.1), Vector3(0.25, -0.12, 0.05), Vector3(0.5, -0.2, 0.16), Vector3(0.05, 0.04, -0.06), fin, teal, 4)
	eye(k, Vector3(0.19, 0.22, -0.31), Vector3(0.75, 0.35, -0.9), 0.075, Color("c8ffe8"), top.lightened(0.2), 0.6)


## Long and quiet, four wings and a row of moons.
static func _moonjaw(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := smooth([[-0.5, 0.012, 0.014, 0.0], [-0.42, 0.048, 0.042, 0.0], [-0.3, 0.085, 0.068, 0.0], [-0.1, 0.105, 0.084, 0.0], [0.12, 0.08, 0.06, 0.0], [0.32, 0.035, 0.024, 0.0], [0.42, 0.018, 0.012, 0.0]], 2)
	skin(k, r, 10, func(t: float, h: float) -> Color:
		return belly if h < -0.25 else (top.darkened(0.22) if h > 0.7 else (top.darkened(0.1) if fposmod(t * 9.0, 1.0) < 0.2 else top)))
	k.box(Vector3(0, -0.04, -0.47), Vector3(0.045, 0.018, 0.16), belly.darkened(0.05), Basis(Vector3.RIGHT, 0.2))
	for i in 5:
		for s: float in [-1.0, 1.0]:
			k.rod(Vector3(0.018 * s, -0.035, -0.53 + i * 0.026), Vector3(0.019 * s, -0.012, -0.53 + i * 0.026), 0.005, 0.001, 4, Color("fdfbf0"))
	var light := MeshKit.glow(Color("bfe6ff"), 0.9)
	var edge := MeshKit.glow(Color("a9d8ff"), 0.45)
	blades(k, Vector3(0.07, 0.04, -0.2), Vector3(0.07, 0.03, -0.04), Vector3(0.34, 0.2, 0.16), Vector3(0.08, 0.09, -0.08), fin, edge, 6)
	blades(k, Vector3(0.07, -0.03, -0.14), Vector3(0.065, -0.03, 0.02), Vector3(0.28, -0.19, 0.2), Vector3(0.07, -0.05, -0.06), fin, edge, 5)
	blades(k, Vector3(0.03, 0.0, 0.2), Vector3(0.025, 0.0, 0.28), Vector3(0.13, 0.06, 0.38), Vector3(0.02, 0.02, -0.02), fin, edge, 3)
	for s: float in [-1.0, 1.0]:
		blade(k, Vector3(0, 0.015 * s, 0.39), Vector3(0, 0.0, 0.44), Vector3(0, 0.2 * s, 0.58), Vector3(0, 0.03 * s, -0.04), fin, edge, 5)
		# Moons, waning toward the tail.
		for i in 6:
			var z := -0.24 + i * 0.085
			var big := 0.026 - i * 0.0028
			for j in 4:
				var a := -1.2 + j * 0.6
				var p := on_skin(r, z - cos(a) * big, 0.12 + sin(a) * big * 11.0, 0.004) * Vector3(s, 1, 1)
				k.box(p, Vector3.ONE * big * 0.62, light)
	blade(k, Vector3(0, 0.1, -0.12), Vector3(0, 0.085, 0.08), Vector3(0, 0.25, 0.2), Vector3(0, 0.05, -0.05), fin, edge, 5)
	eye(k, Vector3(0.048, 0.022, -0.385), Vector3(1, 0.2, -0.4), 0.033, Color("fff3b0"), top.darkened(0.3), 0.8, true)


## Never needed eyes. Feathery gills instead.
static func _loach(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	var r := smooth([[-0.5, 0.055, 0.075, -0.015], [-0.42, 0.095, 0.115, 0.0], [-0.28, 0.1, 0.105, 0.0], [-0.06, 0.11, 0.09, 0.0], [0.18, 0.08, 0.052, 0.0], [0.36, 0.035, 0.02, 0.0]], 2)
	skin(k, r, 10, func(t: float, h: float) -> Color:
		return belly if h < -0.1 else (top.lightened(0.14) if t < 0.2 else top.lerp(belly, 0.25 * (0.5 + 0.5 * sin(t * 30.0)))))
	var pink := Color("ff8fa6")
	for s: float in [-1.0, 1.0]:
		for i in 3:
			var root := Vector3(0.1 * s, 0.03 + 0.03 * i, -0.3 + 0.02 * i)
			var tip := root + Vector3((0.15 - 0.02 * i) * s, 0.01 + 0.07 * i, 0.1)
			k.rod(root, tip, 0.016, 0.006, 5, pink)
			for j in 4:
				var p := root.lerp(tip, 0.3 + 0.2 * j)
				k.fin(p, p + Vector3(0.02 * s, 0.055, 0.03), p + Vector3(0.03 * s, 0.0, 0.015), MeshKit.glow(pink.lightened(0.15), 0.25))
				k.fin(p, p + Vector3(0.02 * s, -0.045, 0.035), p + Vector3(0.03 * s, 0.0, 0.015), MeshKit.glow(pink.lightened(0.15), 0.25))
		for i in 2:
			var from := Vector3(0.05 * s, -0.03, -0.49)
			var mid := from + Vector3(0.1 * s, -0.04 - 0.03 * i, -0.07 + 0.05 * i)
			k.rod(from, mid, 0.008, 0.006, 4, fin)
			k.rod(mid, mid + Vector3(0.09 * s, -0.05, 0.05 + 0.03 * i), 0.006, 0.002, 4, fin)
		# Closed lids where eyes would be, and a small smile.
		k.box(Vector3(0.092 * s, 0.035, -0.415), Vector3(0.02, 0.008, 0.045), top.darkened(0.3), Basis(Vector3.UP, 0.35 * s))
		k.box(Vector3(0.03 * s, -0.035, -0.508), Vector3(0.05, 0.008, 0.012), top.darkened(0.35), Basis(Vector3.BACK, 0.25 * s))
		blade(k, Vector3(0, 0.02 * s, 0.33), Vector3(0, 0.0, 0.39), Vector3(0, 0.15 * s, 0.52), Vector3(0, 0.05 * s, 0.0), fin, belly, 4)
	blade(k, Vector3(0, 0.1, -0.12), Vector3(0, 0.06, 0.26), Vector3(0, 0.2, 0.24), Vector3(0, 0.05, -0.06), fin, belly, 5)
	blades(k, Vector3(0.095, -0.05, -0.24), Vector3(0.09, -0.06, -0.14), Vector3(0.26, -0.12, -0.04), Vector3(0.04, 0.02, -0.03), fin, belly, 4)


## Two halves of one fish, held together by a thread of light. Inside they're bright.
static func _twain(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var rings := smooth([[-0.48, 0.03, 0.03, -0.01], [-0.4, 0.13, 0.085, 0.0], [-0.22, 0.23, 0.15, 0.015], [0.0, 0.21, 0.14, 0.01], [0.2, 0.1, 0.07, 0.0], [0.34, 0.035, 0.025, 0.0]], 2)
	var light := MeshKit.glow(belly, 0.7)
	var deep := MeshKit.glow(belly.darkened(0.35), 0.55)
	var sides := 7
	for s: float in [-1.0, 1.0]:
		k.part = 0.25 if s < 0.0 else 0.75
		k.away = Vector3(0.36 * s, 0.05 * s, 0.1 * s)
		var loops: Array = []
		for r: Array in rings:
			var loop: Array[Vector3] = []
			for j in sides + 1:
				var a := -PI / 2 + PI * j / sides
				loop.append(Vector3(cos(a) * r[2] * s, sin(a) * r[1] + r[3], r[0]))
			loops.append(loop)
		for i in rings.size() - 1:
			var mid := Vector3(0, (rings[i][3] + rings[i + 1][3]) * 0.5, (rings[i][0] + rings[i + 1][0]) * 0.5)
			for j in sides:
				var h := (j + 0.5) / sides
				var c := top.lightened(0.16) if h > 0.8 else (top.darkened(0.14) if (i + j) % 3 == 0 else top)
				k.quad_out(loops[i][j], loops[i][j + 1], loops[i + 1][j + 1], loops[i + 1][j], c, mid)
			# The cut: ribs of light from the edge to the middle, like a geode.
			var m := Vector3(0.002 * s, 0, 0)
			var bone0 := Vector3(0.03 * s, rings[i][3], rings[i][0])
			var bone1 := Vector3(0.03 * s, rings[i + 1][3], rings[i + 1][0])
			for e: int in [0, sides]:
				k.fin(loops[i][e] + m, loops[i + 1][e] + m, bone1, light if i % 2 else deep)
				k.fin(loops[i][e] + m, bone1, bone0, light if i % 2 else deep)
		# Every half has its own tail, its own wing and one eye.
		blade(k, Vector3(0.012 * s, 0.03, 0.29), Vector3(0.012 * s, -0.02, 0.35), Vector3(0.05 * s, 0.2 * s, 0.56), Vector3(0.02 * s, 0.03 * s, -0.03), fin, light, 5)
		blade(k, Vector3(0.135 * s, 0.03, -0.14), Vector3(0.13 * s, -0.05, 0.02), Vector3(0.36 * s, -0.04, 0.2), Vector3(0.06 * s, 0.07, -0.06), fin, light, 5)
		blade(k, Vector3(0.015 * s, 0.225 * s, -0.16), Vector3(0.015 * s, 0.17 * s, 0.08), Vector3(0.03 * s, 0.4 * s, 0.2), Vector3(0, 0.05 * s, -0.05), fin, light, 4)
		_one_eye(k, Vector3(0.105 * s, 0.05, -0.3), Vector3(s, 0.15, -0.5), 0.062, Color("ffe27a"), top.darkened(0.3))
	# The thread stays in the middle.
	k.away = Vector3.ZERO
	for i in 7:
		k.part = 0.1 + i * 0.12
		k.blob(Vector3(0, 0.012 * sin(i * 1.9), -0.36 + i * 0.1), Vector3.ONE * (0.02 + 0.012 * (i % 2)), MeshKit.glow(Color("fff6d8"), 1.0), 4, 6)


## One eye somewhere, for things that don't have two.
static func _one_eye(k: MeshKit, p: Vector3, out: Vector3, r: float, iris: Color, rim: Color, shine := 0.5) -> void:
	var o := out.normalized()
	k.rod(p - o * r * 0.7, p + o * r * 0.2, r * 1.02, r * 0.98, 10, rim)
	k.rod(p + o * r * 0.2, p + o * r * 0.36, r * 0.82, r * 0.7, 10, MeshKit.glow(iris, shine))
	k.rod(p + o * r * 0.36, p + o * r * 0.46, r * 0.38, r * 0.3, 8, DARK)
	k.box(p + o * r * 0.46 + Vector3(0, r * 0.26, 0), Vector3.ONE * r * 0.2, MeshKit.glow(Color.WHITE, 0.5))


## A pod that opens into a flower of light.
static func _nightbloom(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var r := smooth([[-0.3, 0.03, 0.03, 0.0], [-0.24, 0.085, 0.085, 0.0], [-0.1, 0.12, 0.12, 0.0], [0.08, 0.105, 0.105, 0.0], [0.24, 0.055, 0.055, 0.0], [0.36, 0.02, 0.02, 0.0]], 2)
	skin(k, r, 10, func(t: float, h: float) -> Color: return top.darkened(0.25) if fposmod(h * 2.5 + t * 2.0, 1.0) < 0.35 else top)
	# A lantern heart that shows when the petals are out, and a small sleepy face on it.
	k.blob(Vector3(0, 0, -0.28), Vector3(0.1, 0.1, 0.08), MeshKit.glow(belly, 0.85), 6, 10)
	for s: float in [-1.0, 1.0]:
		k.box(Vector3(0.036 * s, 0.018, -0.353), Vector3(0.018, 0.034, 0.02), DARK)
	k.box(Vector3(0, -0.022, -0.356), Vector3(0.024, 0.009, 0.014), DARK)
	var petals := 7
	var steps := 5
	for i in petals:
		k.part = (i + 1.0) / (petals + 1.0)
		var turn := Basis(Vector3.BACK, TAU * i / petals)
		var glow_in := MeshKit.glow(fin if i % 2 else fin.lerp(belly, 0.45), 0.75)
		# The same leaf twice: folded back over the body, and spread out to the front.
		var shut := func(t: float, side: float) -> Vector3:
			var wide := 0.085 * sin(PI * clampf(t * 0.86 + 0.14, 0.0, 1.0))
			return turn * Vector3(side * wide, 0.105 + 0.045 * sin(t * PI), -0.22 + t * 0.52)
		var open := func(t: float, side: float) -> Vector3:
			var wide := 0.15 * sin(PI * clampf(t * 0.86 + 0.14, 0.0, 1.0))
			return turn * Vector3(side * wide, 0.09 + t * 0.47, -0.22 - 0.2 * sin(t * PI * 0.7) + 0.1 * t * t)
		for j in steps:
			var t0 := float(j) / steps
			var t1 := float(j + 1) / steps
			var a: Vector3 = shut.call(t0, -1.0)
			var b: Vector3 = shut.call(t0, 1.0)
			var c: Vector3 = shut.call(t1, 1.0)
			var d: Vector3 = shut.call(t1, -1.0)
			var a2: Vector3 = open.call(t0, -1.0)
			var b2: Vector3 = open.call(t0, 1.0)
			var c2: Vector3 = open.call(t1, 1.0)
			var d2: Vector3 = open.call(t1, -1.0)
			var lift := turn * Vector3(0, 0.004, 0)
			var front := Vector3(0, 0, -0.004)
			var outer := top.lightened(0.06 * (j % 2))
			k.tri_to(a + lift, b + lift, c + lift, a2 - front, b2 - front, c2 - front, outer)
			k.tri_to(a + lift, c + lift, d + lift, a2 - front, c2 - front, d2 - front, outer)
			k.tri_to(a + lift, c + lift, b + lift, a2 - front, c2 - front, b2 - front, outer)
			k.tri_to(a + lift, d + lift, c + lift, a2 - front, d2 - front, c2 - front, outer)
			k.tri_to(a, c, b, a2 + front, c2 + front, b2 + front, glow_in)
			k.tri_to(a, d, c, a2 + front, d2 + front, c2 + front, glow_in)
			k.tri_to(a, b, c, a2 + front, b2 + front, c2 + front, glow_in)
			k.tri_to(a, c, d, a2 + front, c2 + front, d2 + front, glow_in)
	k.part = 0.0
	k.away = Vector3.ZERO
	for i in 4:
		blade(k, Basis(Vector3.BACK, i * PI / 2) * Vector3(0, 0.02, 0.3), Vector3(0, 0, 0.36), Basis(Vector3.BACK, i * PI / 2 + 0.5) * Vector3(0, 0.11, 0.56), Vector3.ZERO, top, MeshKit.glow(fin, 0.5), 3)


## Slices of crystal that don't touch. Nobody knows what holds them together.
static func _prismit(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var plates := [[-0.4, 0.07, 0.05], [-0.28, 0.14, 0.07], [-0.13, 0.19, 0.08], [0.03, 0.17, 0.08], [0.18, 0.12, 0.065], [0.31, 0.075, 0.05], [0.42, 0.035, 0.05]]
	for i in plates.size():
		var p: Array = plates[i]
		var t := float(i) / (plates.size() - 1)
		k.part = (i + 1) * 0.11
		k.away = Vector3(sin(i * 2.4) * 0.11, cos(i * 1.7) * 0.11, (t - 0.45) * 0.5)
		var c := top.lerp(fin, t)
		var turn := i * 0.26
		# A six-sided slice with sharp edges, light on its faces.
		for j in 6:
			var a := turn + TAU * j / 6.0
			var b := turn + TAU * (j + 1) / 6.0
			var pa := Vector3(cos(a) * p[1] * 0.8, sin(a) * p[1], p[0])
			var pb := Vector3(cos(b) * p[1] * 0.8, sin(b) * p[1], p[0])
			var f := Vector3(0, 0, -p[2] * 0.5)
			var facet := c.lightened(0.22) if j % 3 == 0 else c.darkened(0.1 * (j % 2))
			k.quad_out(pa * Vector3(0.72, 0.72, 1) + f, pb * Vector3(0.72, 0.72, 1) + f, pb, pa, facet, Vector3(0, 0, p[0]))
			k.quad_out(pa, pb, pb * Vector3(0.72, 0.72, 1) - f, pa * Vector3(0.72, 0.72, 1) - f, facet.darkened(0.12), Vector3(0, 0, p[0]))
			var shine := MeshKit.glow(belly.lerp(fin, t), 0.65)
			k.fin(Vector3(0, 0, p[0]) + f, pa * Vector3(0.72, 0.72, 1) + f, pb * Vector3(0.72, 0.72, 1) + f, shine)
			k.fin(Vector3(0, 0, p[0]) - f, pa * Vector3(0.72, 0.72, 1) - f, pb * Vector3(0.72, 0.72, 1) - f, shine)
	# Loose splinters for fins, four around the middle and three at the end.
	for i in 7:
		var tail := i >= 4
		var a := (i * PI / 2 + PI / 4) if not tail else (i * TAU / 3.0 + PI / 2)
		var dir := Vector3(cos(a), sin(a), 0)
		var root := dir * (0.23 if not tail else 0.07) + Vector3(0, 0, -0.08 if not tail else 0.46)
		var tip := dir * (0.42 if not tail else 0.2) + Vector3(0, 0, 0.12 if not tail else 0.6)
		k.part = 0.08 + i * 0.13
		k.away = dir * (0.24 if not tail else 0.14) + Vector3(0, 0, 0.06 if not tail else 0.24)
		k.rod(root, root.lerp(tip, 0.35), 0.006, 0.034, 4, fin.lightened(0.15))
		k.rod(root.lerp(tip, 0.35), tip, 0.034, 0.002, 4, MeshKit.glow(fin.lightened(0.2), 0.45))
	# One eye, straight ahead.
	k.part = 0.11
	k.away = Vector3(0, 0, -0.23)
	_one_eye(k, Vector3(0, 0, -0.425), Vector3(0, 0, -1), 0.058, Color("fff2a8"), top.darkened(0.35), 0.8)


## A string of beads that likes to be apart.
static func _beadle(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var n := 9
	for i in n:
		var t := float(i) / (n - 1)
		var z := -0.4 + t * 0.82
		var big := lerpf(0.078, 0.03, t) * (1.18 if i == 0 else 1.0)
		k.part = (i + 1.0) / (n + 1.0)
		var d := Vector3(sin(i * 2.4), cos(i * 3.1) * 0.75, sin(i * 1.3 + 1.0)).normalized()
		k.away = d * (0.45 + 0.3 * ((i * 7) % 3) / 2.0) if i else Vector3(0, 0.05, -0.2)
		var at := Vector3(0, 0.012 * sin(i * 1.4), z)
		# Half shell, half light: every bead is a tiny lamp with a lid.
		k.blob(at, Vector3.ONE * big * 0.9, MeshKit.glow(belly.lerp(fin, t), 0.85), 5, 8)
		for j in 5:
			var a := TAU * j / 5.0 + i
			var p := at + Vector3(0, big * 0.78, 0)
			var q := at + Vector3(cos(a) * big * 1.02, big * 0.12, sin(a) * big * 1.02)
			var w := at + Vector3(cos(a + TAU / 5.0) * big * 1.02, big * 0.12, sin(a + TAU / 5.0) * big * 1.02)
			k.fin(p + Vector3(0, big * 0.26, 0), q, w, top.darkened(0.12 * (j % 2)))
		for s: float in [-1.0, 1.0]:
			blade(k, at + Vector3(big * 0.85 * s, 0, -big * 0.3), at + Vector3(big * 0.85 * s, -big * 0.2, big * 0.4), at + Vector3(big * 2.4 * s, -big * 0.3, big * 1.3), Vector3(0, big * 0.4, 0), top, MeshKit.glow(fin, 0.5), 2)
		if i == 0:
			# Eyes on stalks, only on the first one.
			for s: float in [-1.0, 1.0]:
				k.rod(at + Vector3(0.03 * s, 0.05, -0.04), at + Vector3(0.062 * s, 0.135, -0.085), 0.01, 0.008, 5, top)
				_one_eye(k, at + Vector3(0.064 * s, 0.145, -0.09), Vector3(0.35 * s, 0.1, -1), 0.032, Color("fff0a0"), top.darkened(0.25))
	k.part = 0.95
	k.away = Vector3(0, 0.1, 0.5)
	for s: float in [-1.0, 1.0]:
		blade(k, Vector3(0, 0.01 * s, 0.43), Vector3(0, 0, 0.47), Vector3(0, 0.1 * s, 0.58), Vector3(0, 0.02 * s, 0), top, MeshKit.glow(fin, 0.6), 3)


## A little paper lantern with opinions. Scared, it puffs up and lights.
static func _lampion(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var ribs := 10
	var rows := 6
	var at := func(a: float, t: float, puff: float) -> Vector3:
		var round_ := sin(PI * clampf(t, 0.0, 1.0))
		return Vector3(cos(a) * (0.085 + 0.125 * round_ + puff * 0.2 * round_), (0.5 - t) * (0.52 - 0.04 * puff), sin(a) * (0.085 + 0.125 * round_ + puff * 0.2 * round_))
	for i in ribs:
		k.part = 0.5
		var a0 := TAU * i / ribs
		var a1 := TAU * (i + 1) / ribs
		var mid := (a0 + a1) * 0.5
		for j in rows:
			var t0 := float(j) / rows
			var t1 := float(j + 1) / rows
			var paper := MeshKit.glow(belly if (i + j) % 2 else belly.lerp(fin, 0.4), 0.42)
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
			var side := Vector3(-sin(a0), 0, cos(a0)) * 0.008
			var out := Vector3(cos(a0), 0, sin(a0)) * 0.007
			for flip: Array in [[p - side + out, p + side + out, v + side + out], [p - side + out, v + side + out, v - side + out]]:
				var go: Array = flip.map(func(x: Vector3) -> Vector3: return x + (p2 - p if x.distance_to(p) < x.distance_to(v) else v2 - v))
				k.tri_to(flip[0], flip[1], flip[2], go[0], go[1], go[2], top)
				k.tri_to(flip[0], flip[2], flip[1], go[0], go[2], go[1], top)
	k.part = 0.0
	k.away = Vector3.ZERO
	k.rod(Vector3(0, 0.24, 0), Vector3(0, 0.29, 0), 0.1, 0.07, 9, top)
	k.rod(Vector3(0, -0.29, 0), Vector3(0, -0.24, 0), 0.07, 0.1, 9, top)
	# Two eyes on top looking where it goes, and tassels it swims with.
	for s: float in [-1.0, 1.0]:
		k.rod(Vector3(0.035 * s, 0.28, -0.02), Vector3(0.07 * s, 0.38, -0.06), 0.014, 0.01, 5, top)
		_one_eye(k, Vector3(0.074 * s, 0.395, -0.07), Vector3(0.3 * s, 0.1, -1), 0.045, Color("fff0a0"), top.darkened(0.25))
	for i in 5:
		var a := TAU * i / 5.0
		var root := Vector3(cos(a) * 0.05, -0.28, sin(a) * 0.05)
		blade(k, root + Vector3(0.012, 0, 0), root - Vector3(0.012, 0, 0), root + Vector3(cos(a) * 0.05, -0.22, sin(a) * 0.05 + 0.07), Vector3(0, 0, 0.03), top, MeshKit.glow(fin, 0.6), 4)
	blades(k, Vector3(0.19, 0.04, -0.04), Vector3(0.19, -0.05, 0.02), Vector3(0.34, -0.02, 0.12), Vector3(0.02, 0.04, -0.02), top, MeshKit.glow(fin, 0.5), 3)


## Drawn in light, with copies of itself trailing behind.
static func _echo(k: MeshKit, top: Color, belly: Color, fin: Color) -> void:
	k.parts = true
	var line := func(points: Array, closed: bool, wide: float, c: Color, off: Vector3, small: float) -> void:
		for i in points.size() - (0 if closed else 1):
			var p: Vector3 = points[i] * small + off
			var q: Vector3 = points[(i + 1) % points.size()] * small + off
			k.rod(p, q, wide, wide, 4, c, false)
	# Its outline from the side, its ribs, and one ring around the middle.
	var side := [Vector3(0, 0, -0.5), Vector3(0, 0.1, -0.34), Vector3(0, 0.17, -0.12), Vector3(0, 0.13, 0.1), Vector3(0, 0.04, 0.28), Vector3(0, 0.2, 0.46), Vector3(0, 0.02, 0.38), Vector3(0, -0.16, 0.46), Vector3(0, -0.03, 0.28), Vector3(0, -0.11, 0.08), Vector3(0, -0.14, -0.14), Vector3(0, -0.08, -0.36)]
	for e in 4:
		k.part = 0.2 + e * 0.2
		k.away = Vector3(0.1 * sin(e * 2.1), 0.12 * sin(e * 1.4), 0.36 * e)
		var fade := 1.0 - e * 0.24
		var c := MeshKit.glow(belly.lerp(fin, e / 3.0), 0.9 * fade)
		var off := Vector3(0, 0, 0.035 * e)
		var size := 1.0 - e * 0.07
		line.call(side, true, 0.0085 * fade, c, off, size)
		for z: Array in [[-0.22, 0.14, 0.1], [0.0, 0.14, 0.105], [0.17, 0.075, 0.05]]:
			var ring := []
			for i in 9:
				var a := TAU * i / 9.0
				ring.append(Vector3(cos(a) * z[2], sin(a) * z[1] + 0.01, z[0]))
			line.call(ring, true, 0.006 * fade, c, off, size)
		for s: float in [-1.0, 1.0]:
			line.call([Vector3(0.1 * s, 0.0, -0.18), Vector3(0.36 * s, 0.1, 0.06), Vector3(0.42 * s, 0.07, 0.2), Vector3(0.1 * s, 0.0, 0.04)], false, 0.0075 * fade, c, off, size)
	# Only the real one has a heart and eyes.
	k.part = 0.05
	k.away = Vector3.ZERO
	k.blob(Vector3(0, 0.01, -0.1), Vector3(0.035, 0.045, 0.06), top, 5, 8)
	k.blob(Vector3(0, 0.01, -0.1), Vector3(0.02, 0.028, 0.075), MeshKit.glow(Color("ffffff"), 1.0), 4, 7)
	for s: float in [-1.0, 1.0]:
		k.blob(Vector3(0.05 * s, 0.045, -0.36), Vector3.ONE * 0.024, MeshKit.glow(Color("ffffff"), 1.0), 4, 7)
