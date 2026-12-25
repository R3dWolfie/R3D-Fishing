class_name FishMesh
## Builds each species once. Fish are 1 unit long, nose toward -Z.
## They're seen small and at 300 lines, so what counts is the outline, the eyes and
## a pattern you can tell apart from across the bay. The shapes themselves are in
## bay_fish.gd, isle_fish.gd, deep_fish.gd and crumpet_fish.gd.

const DARK := Color("17121f")

static var _cache := {}


static func get_mesh(species: int) -> ArrayMesh:
	if not _cache.has(species):
		_cache[species] = _build(species)
	return _cache[species]


## The same fish with a quarter of the work in it, for swimming about far off.
static func get_rough(species: int) -> ArrayMesh:
	var key := "rough%d" % species
	if not _cache.has(key):
		_cache[key] = _build(species, true)
	return _cache[key]


## Sets how a mesh with the fish shader moves: sway, flapping wings, turning petals.
static func animate(mi: GeometryInstance3D, species: int) -> void:
	var s := FishDB.get_species(species)
	mi.set_instance_shader_parameter("swim_amount", s.get("sway", 0.1))
	mi.set_instance_shader_parameter("flap", s.get("flap", 0.0))
	mi.set_instance_shader_parameter("spin", s.get("spin", 0.0))
	if s.has("coils"):
		mi.set_instance_shader_parameter("coils", s.coils)          # long ones have more than one wave in them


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
	if k is FishKit:
		(k as FishKit).skin(rings, maxi(sides, 16), paint)
		return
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
	if k is FishKit:
		(k as FishKit).eyes(at, out, r, iris, shine, slit)
		return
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
	if k is FishKit:
		(k as FishKit).swept(a, b, tip, bend, col, edge, absf(tip.x) > 0.06)
		return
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


# ------------------------------------------------------------------ species

static func _build(species: int, rough := false) -> ArrayMesh:
	var s := FishDB.get_species(species)
	if s.has("model"):
		return ModModel.build(s.model)
	var kit := FishKit.new()
	kit.rough = rough
	if s.has("legend"):
		LegendLooks.shape(kit, s)
	elif s.has("isle"):
		IsleFish.shape(kit, s)
	elif s.has("zone"):
		DeepFish.shape(kit, s)
	elif s.has("shade"):
		CrumpetFish.shape(kit, s)
	else:
		kit.parts = s.get("festival", false)
		BayFish.shape(kit, int(s.get("body", species)), s.top, s.belly, s.fin)
		if s.get("festival", false):
			BayFish.stars(kit, s.shine)
	return kit.commit()
