class_name CrumpetModel
extends RefCounted
## What Crumpet looks like: a round green hill of a shell with plates like mossy cushions, an
## old turtle's head on a thick neck (CrumpetHead), stubby flippers, and on its back an old apple tree, a warm
## puddle and flowers. The ground comes from CrumpetHull, so it's where the feet are.

const SKIN := Color("86a396")          # an old, dusty blue green. The head has its own (CrumpetHead)
const DEEP := Color("68877f")
const PALE := Color("e9deb4")          # chin and belly
const BLUSH := Color("eb9a86")         # on the small ones
const PLATE := [Color("c68a54"), Color("d29a62"), Color("bb7f4d"), Color("cf9259")]
const MOSS := [Color("7ea94c"), Color("8cb656"), Color("72a04b"), Color("97bd5c"), Color("85ae52")]
const SEAM := Color("56823d")
const BARK := Color("80604a")
const LEAF := [Color("6d9f45"), Color("7fb04e"), Color("5f9140")]
const APPLE := Color("f2b43f")
const STONE := [Color("b7aea2"), Color("a59c94"), Color("c5bcae")]
const INK := Color("4a3a33")
const APPLES := 4

const SHOULDER := Vector3(5.0, -0.30, -4.5)
const HIP := Vector3(3.9, -0.42, 6.1)

static var _made := {}
static var _mats := {}


static func skin(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		match kind:
			"grass", "flowers":
				m.shader = preload("res://shaders/crumpet_grass.gdshader")
				m.set_shader_parameter("flowers", kind == "flowers")
			"puddle":
				m.shader = preload("res://shaders/crumpet_puddle.gdshader")
			"steam":
				m.shader = preload("res://shaders/crumpet_steam.gdshader")
			"gulls", "flies":
				m.shader = preload("res://shaders/crumpet_air.gdshader")
				m.set_shader_parameter("gulls", kind == "gulls")
			_:
				m.shader = preload("res://shaders/crumpet.gdshader")
				var with: Dictionary = {
					"meadow": {"leafy": 1.0, "snowy": 0.85}, "tree": {"leafy": 1.0, "snowy": 1.0, "blossom": 1.0, "swaying": 0.012},
					"caps": {"nightly": 1.0, "glow_strength": 1.5}, "snow": {"snowy": 1.0},
				}.get(kind, {})
				for key: String in with:
					m.set_shader_parameter(key, with[key])
		_mats[kind] = m
	return _mats[kind]


static func _mesh(key: String, build: Callable) -> ArrayMesh:
	if not _made.has(key):
		var s := Soft.new()
		build.call(s)
		_made[key] = s.commit()
	return _made[key]


static func _show(parent: Node3D, key: String, build: Callable, kind := "skin", at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh(key, build)
	mi.material_override = skin(kind)
	mi.position = at
	parent.add_child(mi)
	return mi


## Rows of points with a colour each become one smooth surface. Outside is away from `inside`,
## or up for the first `ground` rows: in the dip of the puddle the two aren't the same.
static func surface(s: Soft, rows: Array, cols: Array, inside: Vector3, ground := 0) -> void:
	var wide: int = rows[0].size()
	var norms: Array = []
	for i in rows.size():
		var line := PackedVector3Array()
		for j in wide:
			var side: Vector3 = rows[i][(j + 1) % wide] - rows[i][posmod(j - 1, wide)]
			var along: Vector3 = rows[mini(i + 1, rows.size() - 1)][j] - rows[maxi(i - 1, 0)][j]
			var n := side.cross(along)
			if n.length_squared() < 1e-12:
				n = rows[i][j] - inside
			var out: Vector3 = Vector3.UP if i < ground else rows[i][j] - inside
			line.append((n if n.dot(out) > 0.0 else -n).normalized())
		norms.append(line)
	for i in rows.size() - 1:
		for j in wide:
			var k := (j + 1) % wide
			for t: Array in [[i, j, i, k, i + 1, k], [i, j, i + 1, k, i + 1, j]]:
				var p: Array = [[t[0], t[1]], [t[2], t[3]], [t[4], t[5]]]
				var a: Vector3 = rows[p[0][0]][p[0][1]]
				var b: Vector3 = rows[p[1][0]][p[1][1]]
				var c: Vector3 = rows[p[2][0]][p[2][1]]
				var face := (c - a).cross(b - a)
				if face.length_squared() < 1e-12:
					continue
				if face.dot(norms[p[0][0]][p[0][1]] + norms[p[1][0]][p[1][1]] + norms[p[2][0]][p[2][1]]) < 0.0:
					p = [p[0], p[2], p[1]]
				for q: Array in p:
					s.verts.append(rows[q[0]][q[1]])
					s.norms.append(norms[q[0]][q[1]])
					s.cols.append(cols[q[0]][q[1]])


# ------------------------------------------------------------------ the shell

static func _ground_colour(x: float, z: float) -> Color:
	var r := CrumpetHull.out(x, z)
	var on := CrumpetHull.plate(x, z)
	var which := int(on.y)
	var c: Color = MOSS[which % MOSS.size()]
	var deep := exp(-on.x * on.x * 5.0)
	if which >= 13:
		# The plates along the edge show their amber, with moss creeping over them.
		var amber: Color = PLATE[which % PLATE.size()]
		var creep := smoothstep(0.86, 0.97, r + 0.035 * sin(which * 2.7) + 0.02 * sin(x * 4.0 + z * 3.0))
		c = c.lerp(amber.lightened(0.10 * (1.0 - deep)), creep)
		c = c.lerp(SEAM.lerp(BARK, creep), deep * 0.8)
	else:
		c = c.lerp(SEAM, deep * 0.75)
	c = c.lightened(0.05 * sin(x * 2.3 + 1.7 * sin(z * 1.9)))
	# The way up at the back is trodden, the flat is short and sunny.
	var back := (1.0 - smoothstep(0.35, 1.05, absf(x))) * smoothstep(5.0, 5.9, z)
	c = c.lerp(Color("c9b877"), back * 0.62)
	var camp := Vector2(x, z).distance_to(CrumpetHull.CAMP)
	c = c.lerp(Color("aac462"), 1.0 - smoothstep(CrumpetHull.CAMP_R - 0.5, CrumpetHull.CAMP_R + 0.5, camp))
	var wet := Vector2(x, z).distance_to(CrumpetHull.PUDDLE)
	if wet < CrumpetHull.PUDDLE_R + 0.6:
		c = c.lerp(Color("b7a679"), 1.0 - smoothstep(CrumpetHull.PUDDLE_R - 0.1, CrumpetHull.PUDDLE_R + 0.45, wet))
	return c


static func _shell(s: Soft) -> void:
	var rows: Array = []
	var cols: Array = []
	var around := 112
	for i in 45:
		var r := pow(i / 44.0, 0.92)
		var line := PackedVector3Array()
		var paint := PackedColorArray()
		for j in around:
			var a := TAU * j / around
			var x := sin(a) * CrumpetHull.HALF.x * r
			var z := cos(a) * CrumpetHull.HALF.y * r
			line.append(Vector3(x, CrumpetHull.height(x, z), z))
			paint.append(_ground_colour(x, z))
		rows.append(line)
		cols.append(paint)
	# Over the edge: a soft lip, rounder in the middle of each plate.
	for i in range(1, 8):
		var t := i / 7.0 * 2.75
		var line := PackedVector3Array()
		var paint := PackedColorArray()
		for j in around:
			var a := TAU * j / around
			var edge := Vector3(sin(a) * CrumpetHull.HALF.x, 0, cos(a) * CrumpetHull.HALF.y)
			var on := CrumpetHull.plate(edge.x, edge.z)
			var fat := 0.30 + 0.12 * (1.0 - exp(-on.x * on.x * 2.0))
			var top: float = rows[44][j].y
			var way := (edge / Vector3(CrumpetHull.HALF.x ** 2, 1, CrumpetHull.HALF.y ** 2)).normalized()
			line.append(edge + way * sin(t) * fat + Vector3.UP * (top - 0.36 + 0.36 * cos(t)))
			var c: Color = PLATE[int(on.y) % PLATE.size()]
			c = c.lerp(BARK, exp(-on.x * on.x * 5.0) * 0.7)
			paint.append(c.lerp(SEAM, 0.35 * smoothstep(1.7, 2.6, t)))
		rows.append(line)
		cols.append(paint)
	# And in again, under it, so there's no gap to look through from below.
	var under := PackedVector3Array()
	var dark := PackedColorArray()
	for j in around:
		var last: Vector3 = rows[-1][j]
		under.append(Vector3(last.x * 0.86, last.y - 0.10, last.z * 0.86))
		dark.append(DEEP.darkened(0.1))
	rows.append(under)
	cols.append(dark)
	surface(s, rows, cols, Vector3(0, -0.2, 0), 45)


## Everything under the edge, down to the belly with its big pale plates.
static func _under(s: Soft) -> void:
	var rows: Array = []
	var cols: Array = []
	for i in 23:
		var r := 1.0 - i / 22.0
		var line := PackedVector3Array()
		var paint := PackedColorArray()
		for j in 64:
			var a := TAU * j / 64.0
			var at := Vector2(sin(a) * 5.78, cos(a) * 7.76) * r
			line.append(Vector3(at.x, lerpf(-0.05, CrumpetHull.BELLY, pow(1.0 - pow(r, 2.6), 0.62)), at.y))
			paint.append(SKIN.lerp(DEEP, 0.35 + 0.35 * smoothstep(1.0, 0.86, r)).lerp(Color("c9a56c"), smoothstep(0.80, 0.72, r)))
		rows.append(line)
		cols.append(paint)
	surface(s, rows, cols, Vector3(0, 0.6, 0))
	# Its belly plates are cushions too, pale and warm, two and two.
	for row: Array in [[-5.05, 1.25, 1.00], [-3.05, 2.05, 1.12], [-0.72, 2.45, 1.32], [1.75, 2.40, 1.28], [4.00, 1.95, 1.08], [5.78, 1.10, 0.82]]:
		for side: float in [-1.0, 1.0]:
			var x: float = float(row[1]) * 0.98 * side
			var r := Vector2(x / 5.78, float(row[0]) / 7.76).length()
			var y := lerpf(-0.05, CrumpetHull.BELLY, pow(1.0 - pow(r, 2.6), 0.62))
			var tilt := Basis(Vector3.BACK, 0.10 * side * float(row[1]) / 2.4) * Basis(Vector3.RIGHT, -0.05 * signf(row[0]) * absf(row[0]) / 3.0)
			s.ball(Vector3(x, y + 0.06, row[0]), Vector3(float(row[1]) * 0.97, 0.26, row[2]), PALE.lightened(0.06 if (rows.size() + int(row[0] * 2.0)) % 2 == 0 else 0.0).lerp(Color("f3d9b0"), 0.25), tilt, 12)


# ------------------------------------------------------------------ flippers and tail

static func _flipper(s: Soft, side: float, long: float, wide: float) -> void:
	var tip := Vector3(long * side, -0.10, long * 0.34)
	s.ball(Vector3(0.05 * side, 0, 0), Vector3(0.95, 0.55, 0.92) * (wide / 1.1), SKIN.lerp(DEEP, 0.15), Basis.IDENTITY, 10)
	s.drop(Vector3(-0.3 * side, 0, -0.1), tip, wide, 0.30, SKIN, true, Vector3.UP)
	s.drop(Vector3(0.1 * side, -0.075, 0.02), tip * 0.97 + Vector3(0, -0.04, 0), wide * 0.90, 0.27, PALE.lerp(SKIN, 0.35), true, Vector3.UP)
	# Scales on the upper side, lighter than the skin between them, smaller towards the tip.
	var foot := Vector3(-0.3 * side, 0, -0.1)
	var along := tip - foot
	var across := along.cross(Vector3.UP).normalized()
	var n := 0
	for row: Array in [[0.24, [0.0]], [0.36, [-0.50, 0.50]], [0.47, [0.0]], [0.55, [-0.66, 0.66]], [0.64, [-0.22, 0.24]], [0.74, [-0.66, 0.66]], [0.81, [0.0]], [0.89, [-0.40, 0.40]]]:
		var f: float = row[0]
		var fat := pow(sin(PI * pow(f, 0.8)), 0.62)
		for q: float in row[1]:
			var rise := sqrt(1.0 - q * q)
			var up := (Vector3.UP * rise * wide + across * q * 0.30).normalized()
			var size := lerpf(0.30, 0.17, f) * (wide / 1.12) * (1.0 if absf(q) < 0.6 else 0.78)
			s.ball(foot + along * f + across * (q * wide * fat) + Vector3.UP * (0.30 * fat * rise - 0.022), Vector3(size * 0.95, 0.050, size * 1.12), CrumpetHead.SCALES[n % 5].lerp(SKIN, 0.30), Basis(Quaternion(Vector3.UP, up)), 6)
			n += 1


static func _tail(s: Soft) -> void:
	# Short and round, with its tip up out of the water.
	s.chain([Vector3(0, -0.12, -0.50), Vector3(0, -0.14, 0.05), Vector3(0, -0.12, 0.40), Vector3(0, -0.04, 0.70), Vector3(0, 0.07, 0.88)], [0.33, 0.29, 0.21, 0.13, 0.075], func(i: int) -> Color: return SKIN.lerp(DEEP, 0.12 * (i % 2)))


# ------------------------------------------------------------------ what grows on it

## Where the tree goes: from its foot, crooked, over the middle.
const TRUNK := [Vector3(0, -0.35, 0), Vector3(-0.06, 0.55, 0.10), Vector3(-0.42, 1.25, 0.02), Vector3(-1.02, 1.95, 0.20), Vector3(-1.30, 2.75, 0.14), Vector3(-1.62, 3.55, 0.05)]
const CROWN := [
	[Vector3(-1.75, 4.55, 0.10), Vector3(1.75, 1.12, 1.62)], [Vector3(-3.15, 4.12, 0.35), Vector3(1.18, 0.82, 1.12)],
	[Vector3(-0.35, 4.20, -0.45), Vector3(1.22, 0.86, 1.15)], [Vector3(-1.95, 4.05, 1.42), Vector3(1.18, 0.76, 0.98)],
	[Vector3(-1.75, 4.18, -1.32), Vector3(1.20, 0.78, 0.98)], [Vector3(-1.45, 5.28, 0.05), Vector3(1.08, 0.72, 1.02)],
	[Vector3(0.62, 2.72, 0.55), Vector3(0.52, 0.36, 0.48)],
]
const HANGS := [Vector3(-2.62, 3.08, 1.25), Vector3(-0.72, 3.06, 1.05), Vector3(-2.85, 3.02, -0.55), Vector3(-0.62, 3.00, -1.00)]


static func tree_at() -> Vector3:
	return Vector3(CrumpetHull.TREE.x, CrumpetHull.height(CrumpetHull.TREE.x, CrumpetHull.TREE.y), CrumpetHull.TREE.y)


static func _tree(s: Soft) -> void:
	s.chain(TRUNK, [0.46, 0.36, 0.33, 0.27, 0.22, 0.14], func(i: int) -> Color: return BARK.lightened(0.05 * (i % 2)))
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		s.drop(Vector3(sin(a) * 0.12, 0.42, cos(a) * 0.12), Vector3(sin(a) * 0.86, -0.22, cos(a) * 0.86), 0.17, 0.15, BARK.darkened(0.06 * (i % 2)), false)
	# Branches, one of them only a stub with a few leaves.
	for branch: Array in [[2, Vector3(-2.2, 3.05, 1.2), 0.16], [3, Vector3(-3.0, 3.65, 0.3), 0.17], [3, Vector3(-0.45, 3.65, -0.45), 0.15], [4, Vector3(-1.8, 3.75, -1.2), 0.14], [1, Vector3(0.60, 2.48, 0.52), 0.13]]:
		var from: Vector3 = TRUNK[branch[0]]
		var to: Vector3 = branch[1]
		var mid := from.lerp(to, 0.5) + Vector3(0.06, 0.16, -0.05)
		s.chain([from, mid, to], [float(branch[2]), float(branch[2]) * 0.8, float(branch[2]) * 0.55], func(_i: int) -> Color: return BARK.lightened(0.03))
	# A knothole.
	s.ball(Vector3(-0.19, 0.95, 0.375), Vector3(0.15, 0.19, 0.06), BARK.darkened(0.45), Basis(Vector3.BACK, 0.5), 7)
	s.ring(Vector3(-0.19, 0.95, 0.385), Vector2(0.16, 0.20), 0.035, BARK.lightened(0.12), Basis(Vector3.BACK, 0.5) * Basis(Vector3.RIGHT, PI / 2))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for n in CROWN.size():
		var at: Vector3 = CROWN[n][0]
		var size: Vector3 = CROWN[n][1]
		s.ball(at, size, LEAF[n % 3], Basis.IDENTITY, 12)
		for i in (15 if n < 6 else 6):
			# Tufts all over it, so its edge is leafy and not a ball.
			var way := Vector3(rng.randfn(), rng.randfn() * 0.8 + 0.15, rng.randfn()).normalized()
			var tuft := rng.randf_range(0.30, 0.46) * clampf(size.x, 0.5, 1.2)
			s.ball(at + way * size * 0.90, Vector3(tuft, tuft * 0.72, tuft), LEAF[(n + i) % 3].lightened(rng.randf_range(-0.04, 0.10)), Basis(Vector3.UP, rng.randf() * TAU), 6)


static func _apple(s: Soft) -> void:
	s.limb(Vector3(0, 0.12, 0), Vector3(0.02, 0.42, 0), 0.018, 0.014, BARK, false, 6)
	s.ball(Vector3.ZERO, Vector3(0.155, 0.142, 0.155), APPLE, Basis.IDENTITY, 9)
	s.ball(Vector3(0.045, 0.01, 0.035), Vector3(0.122, 0.118, 0.13), Color("e97a4a"), Basis.IDENTITY, 8)
	s.drop(Vector3(0.01, 0.17, 0), Vector3(0.17, 0.25, 0.05), 0.06, 0.02, LEAF[1], true, Vector3.UP)


## The apple as something to hold.
static func item(k: MeshKit, id: String) -> bool:
	if id != CrumpetData.APPLE:
		return false
	var s := Soft.new()
	_apple(s)
	DeepLooks.join(k, s)
	return true


## Stones round the puddle, and little caps in the seams that shine at night.
static func _stones(s: Soft) -> void:
	for i in 13:
		var a := TAU * i / 13.0 + 0.2 * sin(i * 2.3)
		var r := CrumpetHull.PUDDLE_R + 0.15 + 0.07 * sin(i * 4.1)
		var at := Vector3(CrumpetHull.PUDDLE.x + sin(a) * r, CrumpetHull.PUDDLE_TOP + 0.07, CrumpetHull.PUDDLE.y + cos(a) * r)
		var big := 0.20 + 0.07 * sin(i * 3.3 + 1.0)
		s.ball(at, Vector3(big * 1.15, big * 0.66, big), STONE[i % 3], Basis(Vector3.UP, a + 0.4 * sin(i * 1.7)), 8)
	for i in 5:
		var a := i * 2.4
		s.ball(Vector3(CrumpetHull.PUDDLE.x + sin(a) * 0.55, CrumpetHull.PUDDLE_TOP - 0.40, CrumpetHull.PUDDLE.y + cos(a) * 0.5), Vector3(0.16, 0.08, 0.13), STONE[i % 3].darkened(0.1), Basis.IDENTITY, 6)


const CAPS := [Vector2(-1.45, -4.05), Vector2(3.55, 0.05), Vector2(-3.6, 0.1), Vector2(2.6, -3.0), Vector2(-1.55, 1.42), Vector2(3.2, 5.0), Vector2(-3.1, 4.6)]

static func _caps(s: Soft) -> void:
	for n in CAPS.size():
		var c := MeshKit.glow(Color("ffc98a") if n % 2 else Color("ffb066"), 0.6)
		for i in 3:
			var a := i * 2.2 + n
			var foot := CrumpetHull.ground(Vector3(CAPS[n].x + sin(a) * 0.17, 0, CAPS[n].y + cos(a) * 0.17))
			var tall := 0.24 - 0.055 * i
			s.limb(foot - Vector3.UP * 0.05, foot + Vector3.UP * tall, 0.035, 0.028, Color("f3e6cd"), false, 7)
			s.ball(foot + Vector3.UP * tall, Vector3(0.105 - 0.018 * i, 0.075, 0.105 - 0.018 * i), c, Basis.IDENTITY, 7)


static func _bubble(s: Soft) -> void:
	s.ball(Vector3.ZERO, Vector3.ONE, Color.WHITE, Basis.IDENTITY, 12)


static func blades() -> ArrayMesh:
	if not _made.has("blades"):
		var k := MeshKit.new()
		for i in 5:
			var a := i * 1.3
			var b := Vector3(cos(a), 0, sin(a)) * 0.10
			k.fin(b + Vector3(0.045, 0, 0), b * 2.0 + Vector3(0, 0.34, 0), b - Vector3(0.045, 0, 0), Color("77a54a").lightened(0.05 * i))
		_made["blades"] = k.commit()
	return _made["blades"]


static func flower(i: int) -> ArrayMesh:
	var key := "flower%d" % i
	if not _made.has(key):
		var k := MeshKit.new()
		Plants.flower(k, ["daisy", "bluebell", "poppy"][i], Vector3.ZERO, 0.62, i)
		_made[key] = k.commit()
	return _made[key]


## Grass or flowers over the shell, all in one draw each.
static func _many(parent: Node3D, mesh: Mesh, kind: String, count: int, seed_: int, seams: float, size: Vector2, far: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var spots: Array[Transform3D] = []
	var tries := 0
	while spots.size() < count and tries < count * 30:
		tries += 1
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf()) * 0.965
		var x := sin(a) * CrumpetHull.HALF.x * r
		var z := cos(a) * CrumpetHull.HALF.y * r
		var p := Vector2(x, z)
		var big := rng.randf_range(size.x, size.y)
		if p.distance_to(CrumpetHull.PUDDLE) < CrumpetHull.PUDDLE_R + 0.42 or p.distance_to(CrumpetHull.TREE) < 0.55 or absf(x) < 0.75 and z > 5.4:
			continue
		if p.distance_to(CrumpetHull.CAMP) < CrumpetHull.CAMP_R - 0.1:
			if kind == "flowers" or rng.randf() < 0.55:
				continue
			big *= 0.6
		if rng.randf() < seams and CrumpetHull.plate(x, z).x > 0.42:
			continue
		if r > 0.90:
			big *= 0.75
		var up := CrumpetHull.up(x, z).lerp(Vector3.UP, 0.5).normalized()
		spots.append(Transform3D(Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * big), Vector3(x, CrumpetHull.height(x, z) - 0.02, z)))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, spots[i])
		mm.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), 0, 0))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = skin(kind)
	node.extra_cull_margin = 0.5
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_to_group("meadow")
	mm.visible_instance_count = ceili(mm.instance_count * Settings.now.plants)
	Settings.draw_until(node, far)
	parent.add_child(node)


static func _gull() -> ArrayMesh:
	if not _made.has("gull"):
		var k := MeshKit.new()
		k.blob(Vector3.ZERO, Vector3(0.13, 0.12, 0.34), Color("fbf8f2"), 5, 8)
		k.blob(Vector3(0, 0.03, -0.30), Vector3(0.10, 0.10, 0.12), Color("fbf8f2"), 5, 8)
		k.rod(Vector3(0, 0.02, -0.38), Vector3(0, 0.0, -0.52), 0.035, 0.0, 6, Color("f7a53a"))
		k.fin(Vector3(-0.07, 0, 0.28), Vector3(0, 0.02, 0.52), Vector3(0.07, 0, 0.28), Color("e3e6ea"))
		for s: float in [-1.0, 1.0]:
			k.fin(Vector3(0.05 * s, 0.02, -0.16), Vector3(0.58 * s, 0.02, -0.10), Vector3(0.05 * s, 0.02, 0.15), Color("eef0f2"))
			k.fin(Vector3(0.58 * s, 0.02, -0.10), Vector3(0.50 * s, 0.02, 0.11), Vector3(0.05 * s, 0.02, 0.15), Color("e3e6ea"))
			k.fin(Vector3(0.58 * s, 0.02, -0.10), Vector3(1.10 * s, 0.02, 0.10), Vector3(0.50 * s, 0.02, 0.11), Color("aab4bf"))
		_made["gull"] = k.commit()
	return _made["gull"]


## What flies: the numbers say how, the shader does it.
static func _flying(parent: Node3D, mesh: Mesh, kind: String, count: int, far: float, places: Callable) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = count
	var rng := RandomNumberGenerator.new()
	rng.seed = 31
	for i in count:
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, places.call(rng, i)))
		mm.set_instance_custom_data(i, Color((i + rng.randf() * 0.6) / count, rng.randf(), rng.randf(), rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	node.material_override = skin(kind)
	node.custom_aabb = AABB(Vector3(-17, 0, -17), Vector3(34, 60, 34))
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(node, far)
	parent.add_child(node)
	node.name = kind.capitalize()


# ------------------------------------------------------------------ all of it

static func dress(body: Node3D) -> Dictionary:
	var shell := _show(body, "shell", _shell, "meadow")
	var under := _show(body, "under", _under)
	var neck := _show(body, "neck", CrumpetHead.neck, "skin", CrumpetHead.BASE)
	# The head sits on the end of the neck, so CrumpetFace moves the two together.
	var head := Node3D.new()
	head.position = CrumpetHead.JOINT
	body.add_child(head)
	var middle := CrumpetHead.AT - CrumpetHead.JOINT
	_show(head, "skull", CrumpetHead.skull, "snow")
	var jaw := _show(head, "jaw", CrumpetHead.jaw, "skin", middle + CrumpetHead.HINGE)
	var eyes: Array[Node3D] = []
	var lids: Array[Node3D] = []
	var low_lids: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		var socket := Node3D.new()
		socket.position = middle + CrumpetHead.eye_at(side)
		socket.rotation = CrumpetHead.eye_turn(side)
		head.add_child(socket)
		eyes.append(_show(socket, "eye", CrumpetHead.eye))
		lids.append(_show(socket, "lid", CrumpetHead.lid))
		low_lids.append(_show(socket, "low_lid", CrumpetHead.lid.bind(true)))
	var hat := _show(head, "snow_hat", CrumpetHead.snow_hat)
	hat.visible = false
	var fins: Array[Node3D] = []
	for side: float in [-1.0, 1.0]:
		fins.append(_show(body, "fin%d" % int(side), _flipper.bind(side, 3.5, 1.12), "skin", Vector3(SHOULDER.x * side, SHOULDER.y, SHOULDER.z)))
	for side: float in [-1.0, 1.0]:
		fins.append(_show(body, "hind%d" % int(side), _flipper.bind(side, 2.1, 0.86), "skin", Vector3(HIP.x * side, HIP.y, HIP.z)))
	var tail := _show(body, "tail", _tail, "skin", CrumpetHull.TAIL)
	_show(body, "tree", _tree, "tree", tree_at()).extra_cull_margin = 0.5
	var apples: Array[Node3D] = []
	for i in APPLES:
		apples.append(_show(body, "apple", _apple, "skin", tree_at() + HANGS[i]))
		Settings.draw_until(apples[i], 90.0)
	Settings.draw_until(_show(body, "stones", _stones, "snow"), 160.0)
	Settings.draw_until(_show(body, "caps", _caps, "caps"), 160.0)
	_many(body, blades(), "grass", 950, 3, 0.86, Vector2(0.65, 1.25), 110.0)
	for i in 3:
		_many(body, flower(i), "flowers", 120 if i == 0 else 80, 11 + i, 0.93, Vector2(0.85, 1.3), 80.0)
	_puddle(body)
	_flying(body, _gull(), "gulls", 5, 420.0, func(_rng: RandomNumberGenerator, _i: int) -> Vector3: return Vector3.ZERO)
	var spark := MeshKit.new()
	spark.blob(Vector3.ZERO, Vector3.ONE * 0.035, MeshKit.glow(Color("e8ff8a"), 1.0), 3, 5)
	_flying(body, spark.commit(), "flies", 26, 70.0, func(rng: RandomNumberGenerator, _i: int) -> Vector3:
		var a := rng.randf() * TAU
		var at := Vector2(sin(a) * 4.6, cos(a) * 6.4) * sqrt(rng.randf())
		return Vector3(at.x, CrumpetHull.height(at.x, at.y) + rng.randf_range(0.5, 1.8), at.y))
	var bubble := _show(head, "bubble", _bubble, "skin", Vector3.ZERO)
	bubble.material_override = _bubble_skin()
	bubble.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bubble.visible = false
	return {"shell": shell, "under": under, "neck": neck, "head": head, "jaw": jaw, "eyes": eyes, "lids": lids, "low_lids": low_lids, "hat": hat, "fins": fins, "tail": tail, "apples": apples, "bubble": bubble}


static func _bubble_skin() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.95, 1.0, 0.34)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.08
	m.rim_enabled = true
	m.rim = 0.8
	return m


static func _puddle(body: Node3D) -> void:
	var disc := MeshKit.new()
	for i in 6:
		for j in 30:
			var a := TAU * j / 30.0
			var b := TAU * (j + 1) / 30.0
			var r0 := (CrumpetHull.PUDDLE_R + 0.06) * i / 6.0
			var r1 := (CrumpetHull.PUDDLE_R + 0.06) * (i + 1) / 6.0
			disc.quad_out(Vector3(sin(a) * r0, 0, cos(a) * r0), Vector3(sin(a) * r1, 0, cos(a) * r1), Vector3(sin(b) * r1, 0, cos(b) * r1), Vector3(sin(b) * r0, 0, cos(b) * r0), Color.WHITE, Vector3(0, -1, 0))
	var water := MeshInstance3D.new()
	water.mesh = disc.commit()
	water.material_override = skin("puddle")
	water.position = Vector3(CrumpetHull.PUDDLE.x, CrumpetHull.PUDDLE_TOP, CrumpetHull.PUDDLE.y)
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(water, 200.0)
	body.add_child(water)
	var puff := MeshKit.new()
	puff.blob(Vector3.ZERO, Vector3(0.26, 0.22, 0.26), Color.WHITE, 6, 10)
	puff.soften(1.2)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = puff.commit()
	mm.instance_count = 14
	for i in 14:
		var a := i * 2.4
		var r := 0.95 * sqrt((i + 0.5) / 14.0)
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(sin(a) * r, 0.06, cos(a) * r)))
		mm.set_instance_custom_data(i, Color((i + 0.5) / 14.0, 0, 0, 0))
	var steam := MultiMeshInstance3D.new()
	steam.multimesh = mm
	steam.material_override = skin("steam")
	steam.position = water.position
	steam.extra_cull_margin = 1.5
	steam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(steam, 90.0)
	body.add_child(steam)
