class_name NightLooks
## Everything that sleeps in the six night places, as shapes. Round, soft and big eyed. What
## moves is moved by the night_ shaders on the shared clock, so a body is one mesh, however
## many of them there are.

const CREAM := Color("fbeed3")
const INK := Color("33242e")
const WHITE := Color("fffaf2")
const BLUSH := Color("f0a08c")
const STONE := Color("a9a7b4")
const PALE := Color("e9e4da")
const ROSE := Color("e98f9c")
const PEACH := Color("f3b596")
const PLUM := Color("a77a9c")

static var _meshes := {}


## Built once, then shared. With `moving` every corner also says which part of the body it is.
static func mesh(key: String, build_it: Callable, moving := true) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new()
		k.parts = moving
		build_it.call(k)
		_meshes[key] = k.commit()
	return _meshes[key]


## Puts a soft shape in, and asks `part` for the four numbers of each of its corners.
static func _put(k: MeshKit, soft: Soft, part := Callable()) -> void:
	k.verts.append_array(soft.verts)
	k.norms.append_array(soft.norms)
	k.cols.append_array(soft.cols)
	if not k.parts:
		return
	for v in soft.verts:
		var c: Vector4 = part.call(v) if part.is_valid() else Vector4.ZERO
		k._moves.append_array([c.x, c.y, c.z, c.w])


static func _is(c: Vector4) -> Callable:
	return func(_v: Vector3) -> Vector4: return c


static func _glow(c: Color, amount := 0.8) -> Color:
	return MeshKit.glow(c, amount)


## A tube of few sides through these points, thick as `radii` say, round at its end. There are
## dozens of most of these bodies, so a limb costs what you see of it and no more.
static func _tube(s: Soft, points: Array, radii: Array, paint: Callable, sides := 8) -> void:
	var rows: Array = []
	var last := points.size() - 1
	for i in points.size() + 2:
		var at: Vector3 = points[clampi(i, 0, last)]
		var r: float = radii[clampi(i, 0, last)]
		var way: Vector3 = (points[mini(clampi(i, 0, last) + 1, last)] - points[maxi(clampi(i, 0, last) - 1, 0)]).normalized()
		if i > last:
			at += way * r * (0.6 if i == last + 1 else 0.95)
			r *= 0.72 if i == last + 1 else 0.05
		var across := way.cross(Vector3.RIGHT if absf(way.x) < 0.8 else Vector3.FORWARD).normalized()
		var up := across.cross(way)
		var row: Array[Vector3] = []
		for j in sides:
			var a := TAU * j / sides
			row.append(at + (across * cos(a) + up * sin(a)) * r)
		rows.append(row)
	# Rings that turn with the tube: each looks for outside from its own middle.
	for i in rows.size() - 1:
		var a_: Vector3 = points[clampi(i, 0, last)]
		var b_: Vector3 = points[clampi(i + 1, 0, last)]
		var c: Color = paint.call(mini(i, last))
		for j in sides:
			var k := (j + 1) % sides
			var q: Array[Vector3] = [rows[i][j], rows[i][k], rows[i + 1][k], rows[i + 1][j]]
			var n: Array[Vector3] = [(q[0] - a_).normalized(), (q[1] - a_).normalized(), (q[2] - b_).normalized(), (q[3] - b_).normalized()]
			var order := [0, 1, 2, 0, 2, 3]
			if (q[2] - q[0]).cross(q[1] - q[0]).dot(n[0] + n[2]) < 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for t: int in order:
				s.verts.append(q[t])
				s.norms.append(n[t])
				s.cols.append(c)


## A ring lying flat, of few faces.
static func _rim(s: Soft, at: Vector3, r: float, thick: float, c: Color, turn: Basis, steps := 11) -> void:
	for i in steps:
		for j in 4:
			var q: Array[Vector3] = []
			var n: Array[Vector3] = []
			for t: Array in [[0, 0], [1, 0], [1, 1], [0, 1]]:
				var a: float = TAU * (i + t[0]) / steps
				var b: float = lerpf(-0.45, PI + 0.45, (j + t[1]) / 4.0)       # the under side nobody sees
				var out := Vector3(cos(a) * cos(b), sin(b), sin(a) * cos(b))
				q.append(at + turn * (Vector3(cos(a), 0, sin(a)) * r + out * thick))
				n.append(turn * out)
			var order := [0, 1, 2, 0, 2, 3]
			if (q[2] - q[0]).cross(q[1] - q[0]).dot(n[0] + n[2]) < 0.0:
				order = [0, 2, 1, 0, 3, 2]
			for t: int in order:
				s.verts.append(q[t])
				s.norms.append(n[t])
				s.cols.append(c)


# ------------------------------------------------------------------ in every place

## One of the pale round pebbles of the ring.
static func pebble() -> ArrayMesh:
	return mesh("pebble", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ball(Vector3(0, 0.36, 0), Vector3(1.0, 0.62, 0.86), PALE, Basis.IDENTITY, 9)
		_put(k, s), false)


## A broad flat stone with room for two, worn smooth, and a small round coral beside it that bubbles.
static func seat() -> ArrayMesh:
	return mesh("seat", func(k: MeshKit) -> void:
		var s := Soft.new()
		var rows: Array = []
		for spot: Vector2 in [Vector2(-0.45, 0.90), Vector2(-0.12, 1.02), Vector2(0.10, 1.04), Vector2(0.24, 0.99), Vector2(0.33, 0.90), Vector2(0.385, 0.78), Vector2(0.41, 0.62), Vector2(0.405, 0.34), Vector2(0.395, 0.0)]:
			var row: Array[Vector3] = []
			for j in 28:
				var a := TAU * j / 28.0
				var bump := 1.0 + 0.045 * sin(a * 3.0 + 0.6) + 0.03 * sin(a * 5.0)
				row.append(Vector3(cos(a) * spot.y * 1.16 * bump, spot.x + 0.02 * sin(a * 2.0 + 0.8) * spot.y, sin(a) * spot.y * 0.56 * bump))
			rows.append(row)
		s.sheet(rows, func(i: int, _j: int) -> Color: return STONE.darkened(0.12).lerp(PALE.darkened(0.10), clampf(i / 5.0, 0.0, 1.0)), Vector3(0, 0.05, 0), true, false)
		# Two smaller ones keep it company.
		s.ball(Vector3(-1.10, 0.03, 0.34), Vector3(0.34, 0.24, 0.30), STONE.lightened(0.05), Basis(Vector3.UP, 0.4), 9)
		s.ball(Vector3(0.86, 0.00, 0.56), Vector3(0.24, 0.18, 0.22), STONE.darkened(0.06), Basis(Vector3.UP, 1.1), 8)
		# The bubble coral: a plump cushion with little mouths.
		var at := Vector3(1.40, 0.06, 0.02)
		s.ball(at, Vector3(0.33, 0.26, 0.33), Color("8fc7bd"), Basis.IDENTITY, 10)
		for i in 7:
			var a := TAU * i / 6.0
			var out := Vector3(cos(a) * 0.6, 0.82, sin(a) * 0.6).normalized() if i < 6 else Vector3.UP
			s.ball(at + Vector3(out.x * 0.31, out.y * 0.245, out.z * 0.31), Vector3(0.062, 0.03, 0.062), Color("c9ece0"), Basis(Quaternion(Vector3.UP, out)), 6)
			s.ball(at + Vector3(out.x * 0.325, out.y * 0.262, out.z * 0.325), Vector3(0.030, 0.016, 0.030), Color("4e7f7c"), Basis(Quaternion(Vector3.UP, out)), 5)
		_put(k, s), false)


# ------------------------------------------------------------------ Rising Snow

## Where the buds of a snow coral sit: evenly over its upper side. For the coral and its pearls.
static func buds(size: Vector3, many: int, turn: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in many:
		var y := 1.0 - 0.86 * (i + 0.5) / many
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996 + turn
		out.append(Vector3(cos(a) * r * size.x, y * size.y, sin(a) * r * size.z))
	return out


const CORALS := [[Vector3(1.0, 0.86, 1.0), 58, "e58c98"], [Vector3(0.72, 0.60, 0.72), 36, "f0ad8e"], [Vector3(0.48, 0.42, 0.48), 22, "c98bb0"]]


## A cushion of coral, plump like a loaf, with a bud in every dimple.
static func coral(which: int) -> ArrayMesh:
	return mesh("coral%d" % which, func(k: MeshKit) -> void:
		var size: Vector3 = CORALS[which][0]
		var tone := Color(CORALS[which][2])
		var s := Soft.new()
		s.ball(Vector3(0, -0.06, 0), Vector3(size.x * 0.97, size.y * 0.98, size.z * 0.97), tone.darkened(0.16), Basis.IDENTITY, 14)
		_put(k, s)
		for at in buds(size, CORALS[which][1], which * 1.3):
			var out := (at / (size * size)).normalized()
			var lie := Basis(Quaternion(Vector3.UP, out))
			var r := 0.105 * lerpf(0.86, 1.0, size.x)
			var rim := Soft.new()
			_rim(rim, at - out * 0.012, r, r * 0.42, tone.lightened(0.14), lie)
			_put(k, rim)
			var bud := Soft.new()
			bud.ball(at + out * 0.012, Vector3(r * 0.66, r * 0.60, r * 0.66), _glow(CREAM.lerp(tone, 0.45), 0.55), lie, 5)
			_put(k, bud, _is(Vector4(at.x, at.y, at.z, 1.0))))


# ------------------------------------------------------------------ the Little Choir

## A closed eye: a small bow, open to the top.
static func _smile(s: Soft, at: Vector3, r: Vector2, thick: float) -> void:
	var points: Array = []
	var radii: Array = []
	for i in 6:
		var a := PI + PI * i / 5.0
		points.append(at + Vector3(cos(a) * r.x, sin(a) * r.y, 0))
		radii.append(thick)
	_tube(s, points, radii, func(_i: int) -> Color: return INK, 4)


## A garden eel, 1 long, looking along -Z. The top fifth is head.
static func eel() -> ArrayMesh:
	return mesh("eel", func(k: MeshKit) -> void:
		var coat := WHITE
		var s := Soft.new()
		var points: Array = []
		var radii: Array = []
		for i in 17:
			var t := i / 16.0
			points.append(Vector3(0, lerpf(-0.45, 0.82, t), 0))
			radii.append(lerpf(0.050, 0.070, smoothstep(0.0, 0.9, t)))
		_tube(s, points, radii, func(i: int) -> Color: return coat if i % 4 else coat.darkened(0.11))
		s.ball(Vector3(0, 0.875, -0.008), Vector3(0.122, 0.120, 0.124), coat, Basis.IDENTITY, 9)
		s.ball(Vector3(0, 0.832, -0.086), Vector3(0.078, 0.056, 0.060), coat.lerp(CREAM, 0.75), Basis.IDENTITY, 6)
		# A soft crest down its back.
		for i in 6:
			var y := 0.90 - i * 0.115
			s.ball(Vector3(0, y, 0.058 + 0.054 * float(i == 0)), Vector3(0.014, 0.060, 0.034 - 0.003 * i), BLUSH.lerp(CREAM, 0.35), Basis.IDENTITY, 4)
		# Lights along its front, brighter when it sings.
		for i in 5:
			s.ball(Vector3(0, 0.66 - i * 0.135, -0.058 + 0.002 * i), Vector3(0.020 - 0.002 * i, 0.026 - 0.002 * i, 0.010), _glow(CREAM, 0.85), Basis.IDENTITY, 4)
		for x: float in [-1.0, 1.0]:
			var eye := Vector3(x * 0.066, 0.898, -0.094)
			s.ball(eye, Vector3(0.034, 0.041, 0.027), INK, Basis.IDENTITY, 6)
			s.ball(eye + Vector3(0.010, 0.015, -0.022), Vector3(0.0125, 0.0135, 0.007), _glow(WHITE, 0.4), Basis.IDENTITY, 4)
			s.ball(eye + Vector3(-0.010, -0.013, -0.022), Vector3(0.006, 0.006, 0.005), _glow(WHITE, 0.3), Basis.IDENTITY, 4)
			s.ball(Vector3(x * 0.092, 0.843, -0.078), Vector3(0.022, 0.014, 0.012), BLUSH, Basis.IDENTITY, 4)
		_put(k, s)
		for x: float in [-1.0, 1.0]:
			var lid := Soft.new()
			var eye := Vector3(x * 0.066, 0.898, -0.094)
			lid.ball(eye, Vector3(0.039, 0.046, 0.032), coat.darkened(0.05), Basis.IDENTITY, 6)
			_smile(lid, eye + Vector3(0, -0.004, -0.032), Vector2(0.024, 0.016), 0.0045)
			_put(k, lid, _is(Vector4(eye.x, eye.y, eye.z, 3.0)))
		var mouth := Soft.new()
		var at := Vector3(0, 0.826, -0.142)
		mouth.ball(at, Vector3(0.027, 0.030, 0.012), Color("7c3f4c"), Basis.IDENTITY, 5)
		_put(k, mouth, _is(Vector4(at.x, at.y, at.z, 2.0))))


## A low heap of sand where somebody lives. The shader gives it the colour of the ground.
static func mound() -> ArrayMesh:
	return mesh("mound", func(k: MeshKit) -> void:
		var s := Soft.new()
		var rows: Array = []
		for spot: Vector2 in [Vector2(-0.03, 0.30), Vector2(0.004, 0.245), Vector2(0.030, 0.185), Vector2(0.044, 0.135), Vector2(0.036, 0.095), Vector2(0.012, 0.070), Vector2(-0.02, 0.05)]:
			var row: Array[Vector3] = []
			for j in 16:
				var a := TAU * j / 16.0
				row.append(Vector3(cos(a), 0, sin(a)) * spot.y * (1.0 + 0.05 * sin(a * 3.0)) + Vector3.UP * spot.x)
			rows.append(row)
		s.sheet(rows, func(i: int, _j: int) -> Color: return Color.WHITE if i < 4 else Color.BLACK, Vector3(0, -0.5, 0), true, false)
		_put(k, s), false)


# ------------------------------------------------------------------ the Snail Tree

const TURNS := 8.0
const TREE_HIGH := 8.4
const TREE_WIDE := 2.45


static func tree_reach(u: float) -> float:
	return lerpf(TREE_WIDE, 0.30, pow(u, 0.88))


## The stair weed: a trunk and one broad leaf that winds round it up to the tip.
static func tree() -> ArrayMesh:
	return mesh("tree", func(k: MeshKit) -> void:
		var steps := 300
		var leaf := Color("4f9a86")
		var rim := Color("a5d6a8")
		var trunk := Soft.new()
		for i in 22:
			var a := i / 22.0
			var b := (i + 1) / 22.0
			trunk.limb(Vector3(0, 0.36 + TREE_HIGH * a - 0.6 * float(i == 0), 0), Vector3(0, 0.36 + TREE_HIGH * b, 0), lerpf(0.21, 0.07, a), lerpf(0.21, 0.07, b), Color("3f7f74").lerp(leaf, a), false, 12)
		trunk.ball(Vector3(0, 0.36 + TREE_HIGH, 0), Vector3(0.16, 0.10, 0.16), rim, Basis.IDENTITY, 8)
		# A fat foot that holds on to the sand.
		for i in 7:
			var a := TAU * i / 7.0 + 0.3
			trunk.drop(Vector3(cos(a) * 0.12, 0.42, sin(a) * 0.12), Vector3(cos(a) * 0.92, -0.10, sin(a) * 0.92), 0.17, 0.15, Color("3f7f74"), false, Vector3.UP)
		_put(k, trunk, func(v: Vector3) -> Vector4: return Vector4(0, clampf((v.y - 0.36) / TREE_HIGH, 0.0, 1.0), 0, 0))
		var rows: Array = []
		for i in steps + 1:
			var u := float(i) / steps
			var a := u * TURNS * TAU
			var far := tree_reach(u)
			var row: Array[Vector3] = []
			# It hangs a little from the trunk, and its edge goes in waves.
			var frill := (0.050 * sin(a * 9.0) + 0.02 * sin(a * 4.0)) * lerpf(1.0, 0.55, u)
			# It starts as a leaf tip that lies on the sand, so whoever wants up can just walk on.
			var grown := smoothstep(0.0, 0.045, u)
			for part: float in [0.0, 0.30, 0.62, 0.86, 1.0]:
				var r := lerpf(lerpf(far * 0.90, lerpf(0.20, 0.06, u), grown), far, part)
				var share := r / far
				row.append(Vector3(cos(a) * r, 0.03 + TREE_HIGH * u + (0.39 - 0.13 * far * share * share) * grown + (0.03 + frill) * grown * pow(part, 4.0), sin(a) * r))
			rows.append(row)
		var ramp := Soft.new()
		_ribbon(ramp, rows, func(i: int, j: int) -> Color:
			return (leaf.lightened(0.05 * float((i / 3) % 2)) if j < 3 else rim))
		_put(k, ramp, func(v: Vector3) -> Vector4: return Vector4(0, clampf((v.y - 0.33) / TREE_HIGH, 0.0, 1.0), 0, 0))
		# Its rim is thick and round.
		var edge := Soft.new()
		for i in steps:
			var a: Vector3 = rows[i][4]
			var b: Vector3 = rows[i + 1][4]
			var over := (b - a) * 0.12
			edge.limb(a - over, b + over, 0.036, 0.036, rim, false, 7)
		_put(k, edge, func(v: Vector3) -> Vector4: return Vector4(0, clampf((v.y - 0.40) / TREE_HIGH, 0.0, 1.0), 0, 0))
		# Berries hang under the rim, all the way up.
		var tones := [Color("ffb84f"), Color("ff8d8d"), Color("ffe2a0"), Color("8fe0c8"), Color("ffb84f"), Color("c9a5ff")]
		var s := 0.04
		var n := 0
		while s < 1.0:
			var u := 1.0 - sqrt(1.0 - s)
			var a := u * TURNS * TAU
			var far := tree_reach(u) + 0.02
			var berry := Soft.new()
			var at := Vector3(cos(a) * far, 0.03 + TREE_HIGH * u + (0.39 - 0.13 * far) * smoothstep(0.0, 0.045, u) - 0.055, sin(a) * far)
			var fat := 0.056 if n % 3 else 0.076
			berry.ball(at, Vector3.ONE * fat, _glow(tones[n % tones.size()], 0.92), Basis.IDENTITY, 5)
			_put(k, berry, _is(Vector4(n * 0.137, u, 0, 1)))
			n += 1
			s += 1.0 / 168.0)


## Rows of points as a surface with both sides, normals up. Lighter than Soft.sheet, which
## has to find out where outside is.
static func _ribbon(s: Soft, rows: Array, paint: Callable) -> void:
	for i in rows.size() - 1:
		var a: Array[Vector3] = rows[i]
		var b: Array[Vector3] = rows[i + 1]
		for j in a.size() - 1:
			var n := (b[j] - a[j]).cross(a[j + 1] - a[j])
			n = (n if n.y > 0.0 else -n).normalized()
			var c: Color = paint.call(i, j)
			var corners := [a[j], a[j + 1], b[j + 1], a[j], b[j + 1], b[j]]
			if (corners[2] - corners[0]).cross(corners[1] - corners[0]).dot(n) < 0.0:
				corners = [a[j], b[j + 1], a[j + 1], a[j], b[j], b[j + 1]]
			for p: Vector3 in corners:
				s.verts.append(p)
				s.norms.append(n)
				s.cols.append(c)


const HOUSES := [Color("e8937a"), Color("f0c078"), Color("d98fb0"), Color("8fb8d8"), Color("c4a0dc")]


## A snail with a round house: a door, two windows, a chimney pot. It goes along -Z.
static func snail(house: int) -> ArrayMesh:
	return mesh("snail%d" % house, func(k: MeshKit) -> void:
		var tone: Color = HOUSES[house]
		var skin := Color("f2d9b8")
		var s := Soft.new()
		# The foot: long, low and soft.
		s.ball(Vector3(0, 0.055, 0.02), Vector3(0.115, 0.055, 0.30), skin, Basis.IDENTITY, 7)
		s.ball(Vector3(0, 0.125, -0.215), Vector3(0.088, 0.105, 0.088), skin, Basis.IDENTITY, 7)
		s.ball(Vector3(0, 0.145, -0.292), Vector3(0.030, 0.016, 0.014), Color("b9745f"), Basis.IDENTITY, 5)
		for x: float in [-1.0, 1.0]:
			s.ball(Vector3(x * 0.056, 0.145, -0.276), Vector3(0.018, 0.013, 0.012), BLUSH, Basis.IDENTITY, 5)
		_put(k, s)
		var h := Soft.new()
		h.ball(Vector3(0, 0.265, 0.055), Vector3(0.190, 0.205, 0.205), tone, Basis.IDENTITY, 9)
		# It winds up to one side, like a bun.
		for i in 9:
			var a := i * 0.62
			var r := 0.150 * (1.0 - i / 9.5)
			for x: float in [-1.0, 1.0]:
				h.ball(Vector3(x * (0.150 + 0.006 * i), 0.265 + sin(a) * r, 0.055 + cos(a) * r), Vector3(0.030, 0.034, 0.034), tone.darkened(0.14), Basis.IDENTITY, 4)
		_rim(h, Vector3(0, 0.112, 0.045), 0.160, 0.026, tone.lightened(0.22), Basis.IDENTITY, 14)
		h.limb(Vector3(0.05, 0.445, 0.09), Vector3(0.055, 0.520, 0.095), 0.030, 0.034, tone.darkened(0.2), true, 6)
		_put(k, h, _is(Vector4(0, 0, 0, 1)))
		var w := Soft.new()
		var lamp := _glow(Color("ffc865"), 0.95)
		for at: Array in [[Vector3(0, 0.300, 0.250), Vector3(0.062, 0.070, 0.024)], [Vector3(0, 0.405, -0.095), Vector3(0.060, 0.052, 0.034)]]:
			w.ball(at[0], at[1], lamp, Basis.IDENTITY, 6)
		for x: float in [-1.0, 1.0]:
			w.ball(Vector3(x * 0.186, 0.265, 0.055), Vector3(0.022, 0.058, 0.058), lamp, Basis.IDENTITY, 6)
			w.ball(Vector3(x * 0.128, 0.360, -0.055), Vector3(0.034, 0.036, 0.034), lamp, Basis.IDENTITY, 5)
			w.ball(Vector3(x * 0.128, 0.360, 0.165), Vector3(0.034, 0.036, 0.034), lamp, Basis.IDENTITY, 5)
		_put(k, w, _is(Vector4(0, 0, 0, 2)))
		for x: float in [-1.0, 1.0]:
			var e := Soft.new()
			var foot := Vector3(x * 0.040, 0.190, -0.225)
			var top := Vector3(x * 0.076, 0.335, -0.268)
			_tube(e, [foot, foot.lerp(top, 0.5), top], [0.017, 0.015, 0.014], func(_i: int) -> Color: return skin, 6)
			e.ball(top, Vector3.ONE * 0.038, INK, Basis.IDENTITY, 6)
			e.ball(top + Vector3(0.010, 0.013, -0.029), Vector3(0.012, 0.013, 0.008), _glow(WHITE, 0.6), Basis.IDENTITY, 4)
			_put(k, e, _is(Vector4(foot.x, foot.y, foot.z, 3))))


# ------------------------------------------------------------------ Slow Fireworks

const ARMS := 12


## A feather star: a small round face and twelve feathers. White paint takes its own colour later.
static func feather() -> ArrayMesh:
	return mesh("feather", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ball(Vector3(0, 0.02, 0), Vector3(0.155, 0.130, 0.155), WHITE, Basis.IDENTITY, 11)
		s.ball(Vector3(0, 0.115, 0), Vector3(0.098, 0.045, 0.098), _glow(Color("ffe3a8"), 0.7), Basis.IDENTITY, 7)
		for i in 5:
			var a := TAU * i / 5.0 + 0.3
			s.drop(Vector3(cos(a) * 0.05, -0.07, sin(a) * 0.05), Vector3(cos(a) * 0.13, -0.25, sin(a) * 0.13), 0.026, 0.026, Color("f2d9b8"), true)
		for x: float in [-1.0, 1.0]:
			s.ball(Vector3(x * 0.060, 0.030, -0.140), Vector3(0.029, 0.034, 0.020), INK, Basis.IDENTITY, 7)
			s.ball(Vector3(x * 0.060 + 0.008, 0.043, -0.157), Vector3(0.010, 0.011, 0.006), _glow(WHITE, 0.6), Basis.IDENTITY, 5)
			s.ball(Vector3(x * 0.094, -0.006, -0.124), Vector3(0.017, 0.011, 0.010), BLUSH, Basis.IDENTITY, 5)
		_smile(s, Vector3(0, 0.012, -0.153), Vector2(0.016, 0.012), 0.0045)
		_put(k, s)
		for x: float in [-1.0, 1.0]:
			var lid := Soft.new()
			var eye := Vector3(x * 0.060, 0.030, -0.140)
			lid.ball(eye, Vector3(0.034, 0.039, 0.025), WHITE, Basis.IDENTITY, 7)
			_smile(lid, eye + Vector3(0, -0.002, -0.025), Vector2(0.020, 0.013), 0.0044)
			_put(k, lid, _is(Vector4(eye.x, eye.y, eye.z, 2)))
		for i in ARMS:
			_feather_arm(k, i))


static func _feather_arm(k: MeshKit, i: int) -> void:
	var a := TAU * i / ARMS
	var put := func(p: Vector3, far: float, n: Vector3, c: Color) -> void:
		k.verts.append(p)
		k.norms.append(n.normalized())
		k.cols.append(c)
		k._moves.append_array([a, far, float(i), 1.0])
	var steps := 11
	for j in steps:
		var f0 := float(j) / steps
		var f1 := float(j + 1) / steps
		var r0 := lerpf(0.026, 0.009, f0)
		var r1 := lerpf(0.026, 0.009, f1)
		for q in 5:
			var b0 := TAU * q / 5.0
			var b1 := TAU * (q + 1) / 5.0
			var n0 := Vector3(cos(b0), 0, sin(b0))
			var n1 := Vector3(cos(b1), 0, sin(b1))
			for t: Array in [[n0, r0, f0], [n1, r1, f1], [n1, r0, f0], [n0, r0, f0], [n0, r1, f1], [n1, r1, f1]]:
				put.call(t[0] * t[1], t[2], t[0], WHITE.darkened(0.12))
	# The feather itself: soft little leaves to both sides, longest in the middle.
	var leaves := 15
	for j in leaves:
		var f := (j + 0.4) / leaves
		var long_ := 0.135 * pow(sin(PI * (0.10 + 0.84 * f)), 0.75)
		for side: float in [-1.0, 1.0]:
			var up := Vector3(0, 0.12, -1)
			var tip := WHITE if j % 2 else CREAM.lightened(0.2)
			var root := Vector3(side * 0.008, 0, 0)
			var mid := Vector3(side * long_ * 0.62, 0, 0.012)
			var end := Vector3(side * long_, 0, 0.0)
			var half := 0.030
			var lit := _glow(tip, 0.55)
			for t: Array in [[root, f - half * 0.5], [mid, f + 0.035 - half], [mid, f + 0.035 + half], [mid, f + 0.035 - half], [end, f + 0.065], [mid, f + 0.035 + half], [root, f - half * 0.5], [mid, f + 0.035 + half], [root, f + half * 0.6]]:
				put.call(t[0], clampf(t[1], 0.0, 1.0), up, lit)


## The stone a feather star sleeps on.
static func perch() -> ArrayMesh:
	return mesh("perch", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ball(Vector3(0, -0.02, 0), Vector3(0.40, 0.26, 0.36), STONE.darkened(0.18), Basis(Vector3.UP, 0.4), 10)
		s.ball(Vector3(0.24, -0.06, 0.16), Vector3(0.22, 0.17, 0.20), STONE.darkened(0.08), Basis.IDENTITY, 8)
		s.ball(Vector3(-0.05, 0.13, -0.02), Vector3(0.20, 0.09, 0.19), Color("7f9f8e"), Basis.IDENTITY, 8)
		_put(k, s), false)


const FLOWERS := [["ff9f7f", "ffd9a0"], ["9f8fe8", "e6c8ff"], ["5fc4c0", "c4f5e0"]]


## A plump petal lying outward from the middle, blunt at its end, in two colours.
static func _petal(s: Soft, way: Vector3, from: float, long_: float, wide: float, thick: float, c: Color, end: Color) -> void:
	var side := way.cross(Vector3.UP)
	var rows: Array = []
	var parts := [0.0, 0.16, 0.42, 0.64, 0.82, 0.94, 1.0]
	var full := [0.34, 0.66, 0.94, 1.0, 0.84, 0.52, 0.04]
	for i in parts.size():
		var row: Array[Vector3] = []
		for j in 6:
			var a := TAU * j / 6.0
			row.append(way * (from + long_ * float(parts[i])) + (side * cos(a) * wide + Vector3.UP * sin(a) * thick) * float(full[i]))
		rows.append(row)
	s.sheet(rows, func(i: int, _j: int) -> Color: return c if i < 3 else end, way * (from + long_ * 0.5), true, false)


## Half sea star, half anemone: a bud of round petals that lies back when it opens.
static func flower(which: int) -> ArrayMesh:
	return mesh("flower%d" % which, func(k: MeshKit) -> void:
		var tone := Color(FLOWERS[which][0])
		var end := Color(FLOWERS[which][1])
		var many: int = [9, 11, 8][which]
		var s := Soft.new()
		s.ball(Vector3(0, 0.05, 0), Vector3(0.155, 0.085, 0.155), tone.darkened(0.18), Basis.IDENTITY, 8)
		s.ball(Vector3(0, 0.110, 0), Vector3(0.085, 0.040, 0.085), _glow(end, 0.6), Basis.IDENTITY, 6)
		_put(k, s)
		for ring in 2:
			for i in many:
				var a := TAU * (i + 0.5 * ring) / many
				var way := Vector3(cos(a), 0, sin(a))
				var long_ := 0.46 if ring == 0 else 0.30
				var p := Soft.new()
				_petal(p, way, 0.10, long_, 0.088 if ring == 0 else 0.070, 0.036, tone.lightened(0.10 * ring), _glow(end, 0.72))
				_put(k, p, func(v: Vector3) -> Vector4: return Vector4(way.x, way.z, clampf((v.dot(way) - 0.10) / 0.46, 0.0, 1.0), 1)))


# ------------------------------------------------------------------ Night School

## A small plump squid, upright, looking along -Z: a hat with ears, big eyes, eight short arms.
static func squid() -> ArrayMesh:
	return mesh("squid", func(k: MeshKit) -> void:
		var skin := Color("f3d3dc")
		var s := Soft.new()
		var rows: Array = []
		for spot: Vector2 in [Vector2(-0.040, 0.02), Vector2(-0.038, 0.085), Vector2(-0.01, 0.125), Vector2(0.04, 0.148), Vector2(0.11, 0.156), Vector2(0.19, 0.152), Vector2(0.27, 0.138), Vector2(0.35, 0.114), Vector2(0.42, 0.084), Vector2(0.475, 0.050), Vector2(0.50, 0.020), Vector2(0.507, 0.002)]:
			var row: Array[Vector3] = []
			for j in 16:
				var a := TAU * j / 16.0
				row.append(Vector3(cos(a) * spot.y, spot.x, sin(a) * spot.y))
			rows.append(row)
		s.sheet(rows, func(_i: int, _j: int) -> Color: return skin, Vector3(0, 0.18, 0), true, false)
		_put(k, s)
		var f := Soft.new()
		for x: float in [-1.0, 1.0]:
			f.ball(Vector3(x * 0.135, 0.385, 0.01), Vector3(0.095, 0.075, 0.018), skin.darkened(0.05), Basis(Vector3.BACK, x * 0.55), 6)
		_put(k, f, func(v: Vector3) -> Vector4: return Vector4(v.x, v.y, 0, 2))
		var e := Soft.new()
		for x: float in [-1.0, 1.0]:
			e.ball(Vector3(x * 0.074, 0.105, -0.122), Vector3(0.050, 0.058, 0.036), _glow(WHITE, 0.4), Basis.IDENTITY, 7)
			e.ball(Vector3(x * 0.068, 0.103, -0.146), Vector3(0.032, 0.040, 0.020), INK, Basis.IDENTITY, 6)
			e.ball(Vector3(x * 0.068 + 0.010, 0.119, -0.162), Vector3(0.012, 0.013, 0.007), _glow(WHITE, 0.7), Basis.IDENTITY, 4)
			e.ball(Vector3(x * 0.112, 0.048, -0.104), Vector3(0.020, 0.012, 0.012), BLUSH, Basis.IDENTITY, 5)
		_put(k, e, _is(Vector4(0, 0, 0, 5)))
		for x: float in [-1.0, 1.0]:
			var lid := Soft.new()
			var eye := Vector3(x * 0.074, 0.105, -0.122)
			lid.ball(eye + Vector3(0, 0, -0.006), Vector3(0.055, 0.063, 0.042), skin, Basis.IDENTITY, 7)
			_smile(lid, eye + Vector3(-x * 0.004, -0.010, -0.046), Vector2(0.027, 0.018), 0.0052)
			_put(k, lid, _is(Vector4(eye.x, eye.y, eye.z, 3)))
		for i in 8:
			var a := TAU * (i + 0.5) / 8.0
			var arm := Soft.new()
			var foot := Vector3(cos(a) * 0.070, -0.015, sin(a) * 0.070)
			var tip := Vector3(cos(a) * 0.082, -0.235 - 0.04 * float(i % 2), sin(a) * 0.082)
			var points: Array = []
			var radii: Array = []
			for j in 6:
				var t := j / 5.0
				points.append(foot.lerp(tip, t))
				radii.append(lerpf(0.036, 0.020, t))
			_tube(arm, points, radii, func(_j: int) -> Color: return skin.darkened(0.04), 6)
			_put(k, arm, func(v: Vector3) -> Vector4: return Vector4(a, clampf((-0.015 - v.y) / 0.26, 0.0, 1.0), 0, 1)))


# ------------------------------------------------------------------ the Low Sky

## The four pictures as strokes, 2 wide. One for each round of a night, in this order.
static func drawings() -> Array:
	var boat: Array = [_curve([Vector2(-0.95, -0.18), Vector2(-0.62, -0.50), Vector2(0.0, -0.60), Vector2(0.62, -0.50), Vector2(0.95, -0.18)]),
		_curve([Vector2(-0.95, -0.18), Vector2(0.0, -0.24), Vector2(0.95, -0.18)]), _curve([Vector2(0.02, -0.22), Vector2(0.02, 0.86)]),
		_curve([Vector2(0.10, 0.78), Vector2(0.52, 0.40), Vector2(0.66, -0.06)]), _curve([Vector2(0.10, -0.06), Vector2(0.66, -0.06)]), _curve([Vector2(0.10, 0.78), Vector2(0.10, -0.06)]),
		_curve([Vector2(-0.07, 0.62), Vector2(-0.36, 0.30), Vector2(-0.46, -0.06), Vector2(-0.07, -0.06), Vector2(-0.07, 0.62)]),
		_curve([Vector2(-1.0, -0.74), Vector2(-0.75, -0.66), Vector2(-0.5, -0.76), Vector2(-0.25, -0.68), Vector2(0.0, -0.77), Vector2(0.25, -0.68), Vector2(0.5, -0.76), Vector2(0.75, -0.66), Vector2(1.0, -0.74)])]
	var fish: Array = [_curve([Vector2(-0.90, 0.02), Vector2(-0.62, 0.36), Vector2(-0.15, 0.50), Vector2(0.30, 0.32), Vector2(0.55, 0.05), Vector2(0.95, 0.42), Vector2(0.86, 0.0), Vector2(0.95, -0.42), Vector2(0.55, -0.05), Vector2(0.30, -0.30), Vector2(-0.15, -0.46), Vector2(-0.62, -0.32), Vector2(-0.90, 0.02)]),
		_circle(Vector2(-0.56, 0.12), 0.075), _curve([Vector2(-0.36, 0.30), Vector2(-0.26, 0.02), Vector2(-0.36, -0.26)]),
		_curve([Vector2(-0.25, 0.50), Vector2(-0.05, 0.78), Vector2(0.22, 0.66), Vector2(0.18, 0.40)]), _curve([Vector2(-0.12, -0.02), Vector2(0.03, -0.14), Vector2(0.18, -0.02)]), _curve([Vector2(0.12, 0.12), Vector2(0.24, 0.02), Vector2(0.36, 0.10)]),
		_circle(Vector2(-0.98, 0.40), 0.05), _circle(Vector2(-0.90, 0.64), 0.075)]
	var acorn: Array = [_curve([Vector2(-0.53, 0.05), Vector2(-0.50, -0.22), Vector2(-0.28, -0.60), Vector2(0.0, -0.88), Vector2(0.28, -0.60), Vector2(0.50, -0.22), Vector2(0.53, 0.05)]),
		_curve([Vector2(-0.66, 0.16), Vector2(-0.60, 0.46), Vector2(-0.30, 0.68), Vector2(0.0, 0.73), Vector2(0.30, 0.68), Vector2(0.60, 0.46), Vector2(0.66, 0.16), Vector2(0.34, 0.08), Vector2(0.0, 0.05), Vector2(-0.34, 0.08), Vector2(-0.66, 0.16)]),
		_curve([Vector2(0.0, 0.73), Vector2(0.03, 0.88), Vector2(0.14, 0.99)]), _curve([Vector2(-0.44, 0.40), Vector2(-0.22, 0.26), Vector2(0.0, 0.40), Vector2(0.22, 0.26), Vector2(0.44, 0.40)]),
		_circle(Vector2(-0.17, -0.18), 0.045), _circle(Vector2(0.17, -0.18), 0.045), _curve([Vector2(-0.09, -0.36), Vector2(0.0, -0.42), Vector2(0.09, -0.36)])]
	var heart: Array = []
	for size: float in [0.92, 0.62]:
		var line := PackedVector2Array()
		for i in 41:
			var a := TAU * i / 40.0
			line.append(Vector2(pow(sin(a), 3.0), (13.0 * cos(a) - 5.0 * cos(2 * a) - 2.0 * cos(3 * a) - cos(4 * a)) / 16.0 + 0.08) * size)
		heart.append(line)
	return [boat, acorn, fish, heart]


static func _circle(at: Vector2, r: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 13:
		out.append(at + Vector2.from_angle(TAU * i / 12.0) * r)
	return out


## A soft line through these points.
static func _curve(points: Array) -> PackedVector2Array:
	if points.size() < 3:
		return PackedVector2Array(points)
	var out := PackedVector2Array()
	for i in points.size() - 1:
		var a: Vector2 = points[maxi(i - 1, 0)]
		var b: Vector2 = points[i]
		var c: Vector2 = points[i + 1]
		var d: Vector2 = points[mini(i + 2, points.size() - 1)]
		for j in 10:
			out.append(b.cubic_interpolate(c, a, d, j / 10.0))
	out.append(points[-1])
	return out


## `many` places spread evenly over the strokes of a picture.
static func along(strokes: Array, many: int) -> PackedVector2Array:
	var long_ := 0.0
	for line: PackedVector2Array in strokes:
		for i in line.size() - 1:
			long_ += line[i].distance_to(line[i + 1])
	var gap := long_ / maxf(1.0, many - strokes.size() * 0.5)
	var out := PackedVector2Array()
	for line: PackedVector2Array in strokes:
		var left := 0.0
		for i in line.size() - 1:
			var step := line[i].distance_to(line[i + 1])
			while left <= step:
				if out.size() < many:
					out.append(line[i].lerp(line[i + 1], left / maxf(step, 0.0001)))
				left += gap
			left -= step
	return out
