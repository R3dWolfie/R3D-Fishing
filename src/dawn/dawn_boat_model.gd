class_name DawnBoatModel
extends RefCounted
## A boat hardly bigger than whoever sits in it: round, painted once and mended often, with a
## blanket for a sail. A crooked stick at the bow holds the lamp, another one steers. Zero is the
## waterline, -Z is ahead.

const LONG := 1.48
const WIDE := 0.94
const FLOOR := 0.07
const BENCH := 0.36
const ALONG := 28
const AROUND := 7
const MAST := Vector3(-0.40, 0.0, -0.52)
const SAIL_TOP := 2.90
const SAIL := Vector2(1.36, 0.98)               # how wide and how tall
const SAIL_X := -0.16                           # its middle
const LAMP := Vector3(0.40, 1.02, -1.30)
const HELM := Vector3(0.0, 0.60, 1.40)          # what the stick at the stern turns round
const TILLER := Vector3(-0.46, 0.80, 0.24)      # where a paw holds it
const THERMOS := Vector3(-0.27, 0.565, -1.02)
const PAIL := Vector3(0.63, 0.10, 0.44)

const PAINTS := [[Color("d2723a"), Color("c5642f"), Color("dd8349")], [Color("4f9c95"), Color("43897f"), Color("62aba2")]]
const CREAM := Color("f3e4c3")
const WOOD := Color("b98a5c")
const PALE := Color("d9b285")
const DARK := Color("7d5638")
const STICK := Color("8a6243")
const ROPE := Color("d8bd8c")
const BRASS := Color("d9a656")
const TEAL := Color("5aa7a0")
const MUSTARD := Color("e3b04b")
const RED := Color("c4544a")
const PLUM := Color("7d6796")

static var _meshes := {}
static var _wood: ShaderMaterial


static func _made(key: String, build: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k := Soft.new()
		build.call(k)
		_meshes[key] = k.commit()
	return _meshes[key]


static func _show(parent: Node3D, mesh: Mesh, at := Vector3.ZERO, material: Material = null) -> MeshInstance3D:
	if _wood == null:
		_wood = Scenery.material()
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material if material != null else _wood
	mi.position = at
	parent.add_child(mi)
	return mi


## Everything that can move by itself comes back by name. `tint` 1 is the one behind on the rope,
## which has no sail and no lamp.
static func dress(parent: Node3D, tint := 0) -> Dictionary:
	var out := {}
	out["shell"] = _show(parent, _made("shell%d" % tint, _shell.bind(tint)))
	out["inside"] = _show(parent, _made("inside%d" % tint, _inside.bind(tint)))
	Scenery.keep_dry(parent, rim(0.985))
	out["helm"] = _helm(parent)
	if tint == 0:
		_show(parent, _made("mast", _mast))
		out["sail"] = sail(parent)
		out["lamp"] = _lamp(parent)
		out["thermos"] = _show(parent, _made("thermos", _thermos), THERMOS)
	out["names"] = _names(parent)
	return out


## Every closed shape there is of it, for tests/facing.gd.
static func shapes() -> Dictionary:
	var root := Node3D.new()
	dress(root, 0)
	dress(root, 1)
	wreck(root, "")
	bundle()
	root.free()
	var out := {}
	for key: String in _meshes:
		if key != "sail":                       # one sheet, drawn from both sides
			out["small boat, %s" % key] = _meshes[key]
	return out


# ------------------------------------------------------------------ its shape

## Along the boat from -1 at the bow to 1 at the stern.
static func half_width(u: float) -> float:
	return WIDE * pow(maxf(0.0, 1.0 - pow(absf(u), 2.3 if u < 0.0 else 3.6)), 0.52)


static func edge(u: float) -> float:
	return 0.43 + (0.36 * pow(-u, 2.3) if u < 0.0 else 0.15 * pow(u, 2.2))


static func keel(u: float) -> float:
	return -0.30 + (0.70 * pow(-u, 3.4) if u < 0.0 else 0.56 * pow(u, 4.2))


## `t` runs from the edge (0) down to the keel (1).
static func hull(u: float, t: float, side: float, out := 0.0) -> Vector3:
	var a := t * PI * 0.5
	var at := Vector3(side * half_width(u) * pow(maxf(cos(a), 0.0), 0.56), lerpf(edge(u), keel(u), pow(sin(a), 1.12)), u * LONG)
	if out != 0.0:
		at += (at - Vector3(0, 0.75, at.z * 0.55)).normalized() * out
	return at


## Half of how wide it is inside at that height.
static func room(u: float, high: float) -> float:
	var t := asin(clampf(pow(clampf((edge(u) - high) / maxf(edge(u) - keel(u), 0.01), 0.0, 1.0), 1.0 / 1.12), 0.0, 1.0)) / (PI * 0.5)
	return maxf(hull(u, t, 1.0).x - 0.03, 0.01)


static func rim(share := 1.0) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for i in ALONG + 1:
		var u := -cos(PI * i / ALONG)
		out.append(hull(u, 0.0, 1.0) * Vector3(share, 1.0, share))
	return out


# ------------------------------------------------------------------ soft pieces

## A plank with round edges. `size` is all of it, along x, y and z.
static func slab(k: Soft, at: Vector3, size: Vector3, c: Color, turn := Basis.IDENTITY) -> void:
	var rows: Array = []
	var half := size * 0.5
	for s: float in [-1.0, -0.97, -0.90, -0.6, 0.0, 0.6, 0.90, 0.97, 1.0]:
		var f := 0.02 if absf(s) == 1.0 else pow(1.0 - pow(absf(s), 9.0), 0.35)
		var line: Array[Vector3] = []
		for i in 14:
			var a := TAU * i / 14.0
			var y := signf(sin(a)) * pow(absf(sin(a)), 0.42)
			var z := signf(cos(a)) * pow(absf(cos(a)), 0.42)
			line.append(at + turn * Vector3(s * half.x, y * half.y * f, z * half.z * lerpf(f, 1.0, 0.75)))
		rows.append(line)
	k.sheet(rows, func(_i: int, _j: int) -> Color: return c, at, true, false)


## A board nailed over a hole, along the bend of the hull.
static func _patch(k: Soft, side: float, u: Vector2, t: Vector2, c: Color) -> void:
	var rows: Array = []
	for i in 7:
		var line: Array[Vector3] = []
		for j in 6:
			var a := i / 6.0 * 2.0 - 1.0
			var b := j / 5.0 * 2.0 - 1.0
			# Round corners.
			var r := 1.0 - 0.10 * a * a * b * b
			line.append(hull(lerpf(u.x, u.y, a * r * 0.5 + 0.5), lerpf(t.x, t.y, b * r * 0.5 + 0.5), side, 0.026 if absf(a) < 0.99 and absf(b) < 0.99 else 0.004))
		rows.append(line)
	k.sheet(rows, func(_i: int, j: int) -> Color: return c if j != 2 else c.darkened(0.06), Vector3(0, 0.75, 0), false, false)
	for a: float in [0.14, 0.86]:
		for b: float in [0.18, 0.82]:
			k.ball(hull(lerpf(u.x, u.y, a), lerpf(t.x, t.y, b), side, 0.030), Vector3.ONE * 0.017, DARK, Basis.IDENTITY, 5)


static func _shell(k: Soft, tint: int) -> void:
	var paint: Array = PAINTS[tint]
	var rows: Array = []
	for i in ALONG + 1:
		var u := clampf(-cos(PI * i / ALONG), -0.9995, 0.9995)
		var line: Array[Vector3] = []
		for j in AROUND * 2 + 1:
			var t := absf(j - AROUND) / float(AROUND)
			line.append(hull(u, 1.0 - t, -1.0 if j < AROUND else 1.0))
		rows.append(line)
	k.sheet(rows, func(i: int, j: int) -> Color:
		var row := mini(j, AROUND * 2 - 1 - j)
		if row == 0:
			return CREAM.darkened(0.03 * float((i * 7) % 3))
		if row >= 5:
			return DARK.lightened(0.10)                      # tarred below
		# Boards of different length, some of them bleached.
		var board := (i + row * 5) / 7
		return (paint[(board * 5 + row * 3) % 3] as Color).lerp(CREAM, 0.10 if (board + row * 2) % 5 == 0 else 0.0)
	, Vector3(0, 0.95, 0), false, true)
	# The rim: one round pole bent all the way round, with rope round it where it was mended.
	for side: float in [-1.0, 1.0]:
		var points: Array = []
		var radii: Array = []
		for i in ALONG + 1:
			points.append(hull(clampf(-cos(PI * i / ALONG), -0.9995, 0.9995), 0.0, side) + Vector3.UP * 0.012)
			radii.append(0.052)
		k.chain(points, radii, func(i: int) -> Color: return PALE if (i / 5) % 2 == 0 else PALE.darkened(0.07))
	# Stem and stern post, where the boards meet.
	for u: float in [-1.0, 1.0]:
		var points: Array = []
		var radii: Array = []
		for n in 7:
			points.append(hull(u, n / 6.0 * 0.9, 1.0) + Vector3(0, 0.0, 0.012 * u))
			radii.append(lerpf(0.050, 0.036, n / 6.0))
		if u < 0.0:
			points.push_front(hull(u, 0.0, 1.0) + Vector3(0, 0.10, -0.035))
			radii.push_front(0.054)
		k.chain(points, radii, func(_i: int) -> Color: return PALE.darkened(0.04))
	for row: Array in [[-1.0, -0.30], [1.0, 0.28], [1.0, -0.62], [-1.0, 0.70]]:
		for n in 3:
			var u: float = row[1] + n * 0.036
			var at := hull(u, 0.0, row[0]) + Vector3.UP * 0.012
			var along := (hull(u + 0.02, 0.0, row[0]) - hull(u - 0.02, 0.0, row[0])).normalized()
			k.ring(at, Vector2(0.050, 0.050), 0.018, ROPE.darkened(0.05 * n), Basis(Quaternion(Vector3.UP, along)))
	_patch(k, 1.0, Vector2(-0.56, -0.16), Vector2(0.20, 0.52), PALE)
	_patch(k, -1.0, Vector2(0.18, 0.56), Vector2(0.16, 0.46), TEAL if tint == 0 else MUSTARD)
	_patch(k, 1.0, Vector2(0.38, 0.62), Vector2(0.34, 0.60), MUSTARD)
	_patch(k, -1.0, Vector2(-0.50, -0.26), Vector2(0.40, 0.66), WOOD)


static func _inside(k: Soft, tint: int) -> void:
	# The floor, five long boards.
	var rows: Array = []
	for i in 15:
		var u := lerpf(-0.74, 0.82, i / 14.0)
		var line: Array[Vector3] = []
		for j in 7:
			line.append(Vector3((j / 3.0 - 1.0) * room(u, FLOOR), FLOOR + 0.008 * float(j % 2), u * LONG))
		rows.append(line)
	k.sheet(rows, func(_i: int, j: int) -> Color: return [WOOD, PALE.darkened(0.10), WOOD.darkened(0.08)][j % 3], Vector3(0, -9, 0), false, false)
	# Ribs.
	for u: float in [-0.52, -0.20, 0.30, 0.62]:
		for side: float in [-1.0, 1.0]:
			var points: Array = []
			var radii: Array = []
			for n in 5:
				points.append(hull(u, n * 0.12, side, -0.052))
				radii.append(0.028)
			k.chain(points, radii, func(_i: int) -> Color: return WOOD.darkened(0.05))
	# Benches: one at the stick, one across the middle.
	slab(k, Vector3(0, BENCH - 0.03, 0.80), Vector3(1.56, 0.065, 0.42), PALE)
	slab(k, Vector3(0, BENCH - 0.04, 0.05), Vector3(1.78, 0.065, 0.36), WOOD.lightened(0.05))
	# A little deck in the bow, with a round board in front of it.
	var high := 0.52
	rows = []
	for i in 7:
		var u := lerpf(-0.93, -0.60, i / 6.0)
		var line: Array[Vector3] = []
		for j in 7:
			line.append(Vector3((j / 3.0 - 1.0) * room(u, high), high + 0.03 * (1.0 - pow(j / 3.0 - 1.0, 2.0)), u * LONG))
		rows.append(line)
	k.sheet(rows, func(_i: int, j: int) -> Color: return PALE if j % 2 == 0 else PALE.darkened(0.06), Vector3(0, -9, 0), false, true)
	slab(k, Vector3(0, high - 0.035, -0.60 * LONG), Vector3(1.40, 0.15, 0.06), WOOD)
	# Our things in a bundle, tied with a cord, and a rolled mat under it.
	var sack := Color("a7c4a0") if tint == 0 else MUSTARD.darkened(0.08)
	k.ball(Vector3(0.24, 0.25, -0.58), Vector3(0.32, 0.22, 0.25), sack)
	k.ball(Vector3(0.17, 0.21, -0.51), Vector3(0.35, 0.16, 0.24), sack.darkened(0.03))
	k.ring(Vector3(0.21, 0.245, -0.555), Vector2(0.232, 0.270), 0.016, ROPE, Basis(Vector3.BACK, PI * 0.5))
	k.ring(Vector3(0.20, 0.25, -0.55), Vector2(0.338, 0.262), 0.016, ROPE, Basis(Vector3.BACK, 0.10))
	k.bow(Vector3(0.21, 0.485, -0.55), 0.085, ROPE.lightened(0.1))
	k.stamp(func(x: float, y: float) -> Vector3: return Vector3(0.17, 0.21, -0.51) + Vector3(-0.72 + x, 0.35 + y, 1.0).normalized() * Vector3(0.356, 0.166, 0.246), Vector2.ZERO, Vector2(0.24, 0.30), RED if tint == 0 else TEAL, Vector3(0.17, 0.21, -0.51), Soft.BLOTCH)
	if tint == 0:
		_blanket(k)
		_pail(k)


## Over one side of the middle bench, hanging down in front of it.
static func _blanket(k: Soft) -> void:
	var path := [Vector2(-0.20, 0.17), Vector2(-0.175, 0.30), Vector2(-0.14, 0.355), Vector2(0.0, 0.362), Vector2(0.14, 0.358), Vector2(0.195, 0.32), Vector2(0.215, 0.24), Vector2(0.235, 0.165), Vector2(0.24, 0.12)]
	var rows: Array = []
	for i in path.size():
		var line: Array[Vector3] = []
		for j in 9:
			var s := j / 8.0
			var hang := maxf(0.0, 0.34 - path[i].y) * 3.0
			line.append(Vector3(lerpf(0.24, 0.70, s) + 0.012 * sin(i * 1.3), path[i].y + 0.012 + 0.010 * sin(s * 9.0) * hang, 0.05 + path[i].x + 0.030 * sin(s * 13.0 + 0.8) * hang))
		rows.append(line)
	k.sheet(rows, func(i: int, j: int) -> Color:
		if j == 0 or j == 7:
			return CREAM
		return [RED, MUSTARD, RED.lightened(0.12), TEAL][(i / 2 + j / 2 * 2) % 4], Vector3(0.47, 0.2, 0.05), false, true)


static func _pail(k: Soft) -> void:
	k.limb(PAIL + Vector3.UP * 0.01, PAIL + Vector3.UP * 0.20, 0.095, 0.120, Color("9fb4bd"), false)
	k.ball(PAIL + Vector3.UP * 0.015, Vector3(0.095, 0.02, 0.095), Color("8ba1ab"), Basis.IDENTITY, 6)
	k.ball(PAIL + Vector3.UP * 0.165, Vector3(0.110, 0.012, 0.110), Color("4f7f92"), Basis.IDENTITY, 6)
	k.ring(PAIL + Vector3.UP * 0.20, Vector2(0.120, 0.120), 0.014, Color("b9cbd2"))
	k.arc(Transform3D(Basis(Vector3.UP, 0.5) * Basis(Vector3.RIGHT, 1.2), PAIL + Vector3.UP * 0.20), Vector2(0.12, 0.13), 0.0, PI, 0.010, DARK)


static func _mast(k: Soft) -> void:
	var foot := MAST + Vector3.UP * FLOOR
	k.chain([foot, MAST + Vector3(0.02, 1.0, 0.0), MAST + Vector3(-0.015, 2.0, 0.01), MAST + Vector3(0.03, SAIL_TOP + 0.20, 0.0)], [0.048, 0.042, 0.036, 0.028], func(i: int) -> Color: return STICK if i != 1 else STICK.lightened(0.05))
	k.ball(MAST + Vector3(0.03, SAIL_TOP + 0.22, 0), Vector3.ONE * 0.050, MUSTARD, Basis.IDENTITY, 6)
	# Mended with rope half way up.
	for n in 4:
		k.ring(MAST + Vector3(0.018 - n * 0.002, 1.06 + n * 0.032, 0), Vector2(0.044, 0.044), 0.017, ROPE.darkened(0.04 * n))
	# The pole the sail hangs from, tied on a little crooked.
	var a := Vector3(SAIL_X - SAIL.x * 0.5 - 0.10, SAIL_TOP + 0.035, MAST.z - 0.05)
	var b := Vector3(SAIL_X + SAIL.x * 0.5 + 0.10, SAIL_TOP - 0.005, MAST.z - 0.05)
	k.limb(a, b, 0.032, 0.028, STICK.lightened(0.08))
	for n in 3:
		k.ring(MAST + Vector3(0.03, SAIL_TOP - 0.03 + n * 0.03, -0.025), Vector2(0.050, 0.062), 0.015, ROPE)
	for n in 6:
		var s := (n + 0.5) / 6.0
		k.ring(a.lerp(b, 0.07 + 0.86 * s), Vector2(0.034, 0.034), 0.010, CREAM, Basis(Vector3.BACK, PI * 0.5 + 0.2))
	# Cords from its lower corners to the rim.
	for side: float in [-1.0, 1.0]:
		var corner := Vector3(SAIL_X + side * SAIL.x * 0.5, SAIL_TOP - SAIL.y, MAST.z - 0.05)
		k.limb(corner, hull(-0.10 if side < 0.0 else -0.06, 0.0, side) + Vector3.UP * 0.05, 0.011, 0.011, ROPE, true, 5)


## The blanket it sails with, sewn together from what there was. How full it is comes from outside.
static func sail(parent: Node3D) -> MeshInstance3D:
	if not _meshes.has("sail"):
		var verts := PackedVector3Array()
		var norms := PackedVector3Array()
		var uvs := PackedVector2Array()
		var cols := PackedColorArray()
		var wide := 16
		var tall := 12
		var tones := [CREAM, Color("e9d3a2"), CREAM.darkened(0.06), TEAL.lightened(0.15), CREAM, MUSTARD, Color("e9d3a2"), CREAM.darkened(0.03), RED.lightened(0.08)]
		for j in tall:
			for i in wide:
				var c: Color = tones[((i / 5) + (j / 4) * 3 + (1 if j > 7 else 0)) % tones.size()]
				if i % 5 == 4 or j % 4 == 3:
					c = c.darkened(0.07)
				for q: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1), Vector2i(0, 0), Vector2i(1, 1), Vector2i(0, 1)]:
					var uv := Vector2(float(i + q.x) / wide, float(j + q.y) / tall)
					verts.append(Vector3((uv.x - 0.5) * SAIL.x, -uv.y * SAIL.y, 0))
					norms.append(Vector3.BACK)
					uvs.append(uv)
					cols.append(c)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = cols
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_meshes["sail"] = mesh
	var cloth := ShaderMaterial.new()
	cloth.shader = preload("res://shaders/dawn_sail.gdshader")
	cloth.set_shader_parameter("size", SAIL)
	var mi := _show(parent, _meshes["sail"], Vector3(SAIL_X, SAIL_TOP - 0.01, MAST.z - 0.05), cloth)
	mi.extra_cull_margin = 0.6
	return mi


## The stick at the stern: in front of what it turns round a paw holds it, behind it's a round paddle.
static func _helm(parent: Node3D) -> Dictionary:
	var stick := Node3D.new()
	stick.position = HELM
	parent.add_child(stick)
	_show(stick, _made("stick", func(k: Soft) -> void:
		k.chain([Vector3(0, 0.0, 0.04), Vector3(-0.30, 0.03, -0.22), Vector3(-0.50, 0.08, -0.62), TILLER - HELM], [0.034, 0.034, 0.030, 0.030], func(i: int) -> Color: return STICK if i < 2 else STICK.lightened(0.10))
		for n in 5:
			k.ball((TILLER - HELM) + Vector3(0.004 * n, -0.012 * n, -0.05 + 0.028 * n), Vector3(0.037, 0.037, 0.018), ROPE.darkened(0.03 * (n % 2)), Basis.IDENTITY, 6)))
	var blade := Node3D.new()
	blade.position = HELM
	parent.add_child(blade)
	_show(blade, _made("blade", func(k: Soft) -> void:
		k.chain([Vector3(0, 0.02, 0.03), Vector3(0, -0.22, 0.20), Vector3(0, -0.52, 0.34)], [0.034, 0.032, 0.030], func(_i: int) -> Color: return STICK)
		k.ball(Vector3(0, -0.72, 0.42), Vector3(0.036, 0.29, 0.15), PALE, Basis(Vector3.RIGHT, -0.32))
		k.ball(Vector3(0, -0.70, 0.415), Vector3(0.040, 0.08, 0.152), RED, Basis(Vector3.RIGHT, -0.32))
		for n in 3:
			k.ring(Vector3(0, 0.015 - n * 0.03, 0.035 + n * 0.02), Vector2(0.046, 0.046), 0.017, ROPE)))
	return {"stick": stick, "blade": blade}


static func _lamp(parent: Node3D) -> Dictionary:
	_show(parent, _made("lamp_stick", func(k: Soft) -> void:
		var foot := hull(-0.70, 0.0, 1.0) + Vector3(-0.06, -0.04, 0.0)
		k.chain([foot, foot + Vector3(-0.02, 0.36, -0.06), foot + Vector3(-0.07, 0.68, -0.16), LAMP + Vector3(0.0, 0.26, 0.05), LAMP + Vector3(0.0, 0.245, -0.03)], [0.036, 0.032, 0.027, 0.022, 0.018], func(_i: int) -> Color: return STICK)
		for n in 3:
			k.ring(foot + Vector3(-0.004, 0.06 + n * 0.03, -0.008), Vector2(0.040, 0.040), 0.015, ROPE)))
	var swing := Node3D.new()              # it hangs from the tip
	swing.position = LAMP + Vector3(0, 0.235, -0.02)
	parent.add_child(swing)
	_show(swing, _made("lamp_frame", func(k: Soft) -> void:
		k.limb(Vector3.ZERO, Vector3(0, -0.075, 0), 0.008, 0.008, DARK, true, 5)
		k.ball(Vector3(0, -0.095, 0), Vector3(0.075, 0.030, 0.075), BRASS)
		k.ball(Vector3(0, -0.350, 0), Vector3(0.070, 0.024, 0.070), BRASS)
		k.ring(Vector3(0, -0.225, 0), Vector2(0.137, 0.137), 0.009, BRASS)))
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color("ffdf9a")
	paper.emission_enabled = true
	paper.emission = Color("ffb648")
	paper.emission_energy_multiplier = 1.6
	paper.roughness = 0.9
	var ball := SphereMesh.new()
	ball.radius = 0.132
	ball.height = 0.250
	ball.radial_segments = 18
	ball.rings = 10
	var glow := _show(swing, ball, Vector3(0, -0.225, 0), paper)
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var light := OmniLight3D.new()
	light.light_color = Color("ffbe72")
	light.omni_range = 7.5
	light.omni_attenuation = 1.3
	light.light_energy = 1.5
	light.position = Vector3(0, -0.20, 0.06)
	light.shadow_enabled = false
	swing.add_child(light)
	return {"swing": swing, "paper": paper, "light": light}


static func _thermos(k: Soft) -> void:
	k.limb(Vector3(0, 0.05, 0), Vector3(0, 0.22, 0), 0.066, 0.066, TEAL, false, 14)
	k.ball(Vector3(0, 0.052, 0), Vector3(0.067, 0.052, 0.067), TEAL.darkened(0.12))
	k.ball(Vector3(0, 0.22, 0), Vector3(0.066, 0.038, 0.066), TEAL.lightened(0.08))
	k.ring(Vector3(0, 0.205, 0), Vector2(0.063, 0.063), 0.010, CREAM)
	k.ring(Vector3(0, 0.075, 0), Vector2(0.063, 0.063), 0.010, CREAM)
	k.limb(Vector3(0, 0.245, 0), Vector3(0, 0.300, 0), 0.046, 0.050, CREAM, false, 12)
	k.ball(Vector3(0, 0.300, 0), Vector3(0.050, 0.016, 0.050), CREAM.darkened(0.05))
	k.arc(Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.060, 0.14, 0)), Vector2(0.055, 0.045), 0.0, PI, 0.011, CREAM.darkened(0.08))
	k.flower(Vector3(-0.030, 0.14, 0.062), 0.030, MUSTARD, RED, Basis(Vector3.UP, PI + 0.45))


## Whose boat it is, on both sides of the bow, and small on the board in front of us what this is.
static func _names(parent: Node3D) -> Array[Label3D]:
	var out: Array[Label3D] = []
	for side: float in [-1.0, 1.0]:
		var at := hull(-0.60, 0.115, side, 0.018)
		var ahead := (hull(-0.72, 0.115, side) - hull(-0.48, 0.115, side)).normalized()
		var up := (hull(-0.60, 0.02, side) - hull(-0.60, 0.22, side)).normalized()
		var right := ahead * side                       # to be read from outside
		var l := _word("", at, Basis(right, up, right.cross(up)).orthonormalized(), 40, 0.0030, DARK.darkened(0.25))
		parent.add_child(l)
		out.append(l)
	parent.add_child(_word(AppName.NAME, Vector3(-0.02, 0.485, -0.60 * LONG + 0.034), Basis.IDENTITY, 36, 0.0024, DARK.darkened(0.3)))
	return out


static func _word(text: String, at: Vector3, turn: Basis, size: int, pixel: float, c: Color) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font = preload("res://assets/fonts/Jersey15.ttf")
	l.font_size = size
	l.pixel_size = pixel
	l.outline_size = 0
	l.modulate = c
	l.shaded = true
	l.double_sided = false
	l.alpha_cut = Label3D.ALPHA_CUT_DISCARD          # what's see-through isn't drawn inside a boat (Scenery.keep_dry)
	l.transform = Transform3D(turn, at)
	return l


# ------------------------------------------------------------------ the morning after

## The bundle by itself, lying in the sand.
static func bundle() -> ArrayMesh:
	return _made("bundle", func(k: Soft) -> void:
		var sack := Color("a7c4a0")
		k.ball(Vector3(0.03, 0.17, -0.03), Vector3(0.33, 0.20, 0.25), sack)
		k.ball(Vector3(-0.06, 0.13, 0.04), Vector3(0.34, 0.15, 0.24), sack.darkened(0.03))
		k.ring(Vector3(-0.01, 0.155, 0.0), Vector2(0.21, 0.268), 0.016, ROPE, Basis(Vector3.BACK, PI * 0.5))
		k.ring(Vector3(-0.02, 0.165, 0.0), Vector2(0.342, 0.262), 0.016, ROPE, Basis(Vector3.BACK, 0.10))
		k.bow(Vector3(-0.01, 0.375, 0.0), 0.085, ROPE.lightened(0.1))
		k.limb(Vector3(0.16, 0.25, -0.10), Vector3(0.37, 0.40, -0.17), 0.016, 0.014, PALE)
		k.ball(Vector3(0.40, 0.42, -0.18), Vector3(0.050, 0.016, 0.034), PALE, Basis(Vector3.BACK, 0.6))
		k.stamp(func(x: float, y: float) -> Vector3: return Vector3(-0.06, 0.13, 0.04) + Vector3(-0.5 + x, 0.55 + y, 1.0).normalized() * Vector3(0.346, 0.156, 0.246), Vector2.ZERO, Vector2(0.24, 0.30), RED, Vector3(-0.06, 0.13, 0.04), Soft.BLOTCH))


## Somebody's own hat, or an old straw one for whoever has none on. Its brim is at zero.
static func hat(wear: Array) -> MeshInstance3D:
	var id: String = wear[0] if wear.size() == 2 else "straw_hat"
	var c: Color = Wardrobe.color(wear[1]) if wear.size() == 2 else Color("ecca7c")
	var k := Soft.new()
	Clothes._hat(k, Figure.new("normal"), Wardrobe.of_animal("otter"), Wardrobe.CLOTHES.get(id, {}).get("cut", id), c)
	if k.verts.is_empty():
		Clothes._hat(k, Figure.new("normal"), Wardrobe.of_animal("otter"), "straw_hat", Color("ecca7c"))
	var low := INF
	for v in k.verts:
		low = minf(low, v.y)
	for i in k.verts.size():
		k.verts[i].y -= low + 0.03
	var mi := MeshInstance3D.new()
	mi.mesh = k.commit()
	mi.material_override = Critter.felt()
	return mi


## What's left of it on the beach: no sail, a stump of a mast, and the name on it.
static func wreck(parent: Node3D, whose: String) -> void:
	_show(parent, _made("shell0", _shell.bind(0)))
	_show(parent, _made("wreck", func(k: Soft) -> void:
		var high := 0.52
		var rows: Array = []
		for i in 7:
			var u := lerpf(-0.93, -0.60, i / 6.0)
			var line: Array[Vector3] = []
			for j in 7:
				line.append(Vector3((j / 3.0 - 1.0) * room(u, high), high + 0.03 * (1.0 - pow(j / 3.0 - 1.0, 2.0)), u * LONG))
			rows.append(line)
		k.sheet(rows, func(_i: int, j: int) -> Color: return PALE if j % 2 == 0 else PALE.darkened(0.06), Vector3(0, -9, 0), false, true)
		slab(k, Vector3(0, high - 0.035, -0.60 * LONG), Vector3(1.40, 0.15, 0.06), WOOD)
		for u: float in [-0.52, -0.20]:
			for side: float in [-1.0, 1.0]:
				var points: Array = []
				var radii: Array = []
				for n in 5:
					points.append(hull(u, n * 0.12, side, -0.052))
					radii.append(0.028)
				k.chain(points, radii, func(_i: int) -> Color: return WOOD.darkened(0.05))
		k.chain([MAST + Vector3(0, 0.0, 0), MAST + Vector3(0.01, 0.55, 0), MAST + Vector3(0.02, 0.86, 0.01)], [0.048, 0.043, 0.036], func(_i: int) -> Color: return STICK)
		k.drop(MAST + Vector3(0.02, 0.84, 0.01), MAST + Vector3(0.06, 1.02, 0.02), 0.034, 0.03, STICK.lightened(0.25))
		var foot := hull(-0.70, 0.0, 1.0) + Vector3(-0.06, -0.04, 0.0)
		k.chain([foot, foot + Vector3(-0.02, 0.36, -0.06), foot + Vector3(-0.07, 0.68, -0.16), LAMP + Vector3(0.0, 0.26, 0.05), LAMP + Vector3(0.0, 0.245, -0.03)], [0.036, 0.032, 0.027, 0.022, 0.018], func(_i: int) -> Color: return STICK)
		for n in 3:
			k.ring(foot + Vector3(-0.004, 0.06 + n * 0.03, -0.008), Vector2(0.040, 0.040), 0.015, ROPE)))
	for l: Label3D in _names(parent).slice(0, 2):
		l.text = whose.left(12)
