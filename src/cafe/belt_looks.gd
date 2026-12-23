class_name CafeBeltLooks
extends RefCounted
## The nutshell belt: a round wooden counter with a stream in it, and an island in the middle
## where the water comes from. Walnut halves float round, the other half of each is its lid.

const TOP := 0.80                   # the counter
const WATER := 0.735
const REACH := 0.60                 # from the middle of a bend to the middle of the stream
const WIDE := 0.205                 # half the stream
const OUT := 1.15                   # the edge of the counter
const STRAIGHT := {CafeBelt.KIND: 0.0, CafeBelt.LONG: 1.30}
const PLATE := 0.325

const WOOD := Color("b57a52")
const HONEY := Color("d9a36d")
const MINT := Color("7fb5a8")
const NUT := Color("b9834f")
const MOSS := Color("7fae5f")

static var _mats := {}
static var _water: ShaderMaterial
static var _mesh := {}


static func _cached(key: String, build_it: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		_mesh[key] = k.commit()
	return _mesh[key]


static func material(kind: String, lid := false) -> ShaderMaterial:
	var key := kind + str(lid)
	if not _mats.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/nut_belt.gdshader")
		m.set_shader_parameter("reach", REACH)
		m.set_shader_parameter("straight", STRAIGHT[kind])
		m.set_shader_parameter("pace", CafeBelt.PACE)
		m.set_shader_parameter("part", int(lid))
		_mats[key] = m
	return _mats[key]


static func water() -> ShaderMaterial:
	if _water == null:
		_water = ShaderMaterial.new()
		_water.shader = preload("res://shaders/nut_stream.gdshader")
		_water.set_shader_parameter("pace", CafeBelt.PACE)
	return _water


# ------------------------------------------------------------------ the counter

## The outline of a round thing with straight sides, `r` out from its middle line.
static func _loop(r: float, h: float, bends := 18) -> Array[Vector3]:
	var out: Array[Vector3] = []
	for half in 2:
		var turn := 1.0 if half == 0 else -1.0
		for i in bends + 1:
			var a := PI * i / bends
			out.append(Vector3((h + r * sin(a)) * turn, 0, r * cos(a) * turn))
		if h > 0.0:
			for i in range(1, 6):
				out.append(Vector3(lerpf(h, -h, i / 6.0) * turn, 0, -r * turn))
	return out


## Turned wood: rows of (how far out, how high) all the way round.
static func _turned(k: MeshKit, rows: Array, h: float, col: Color, tint := 0.05) -> void:
	for j in rows.size() - 1:
		var a: Vector2 = rows[j]
		var b: Vector2 = rows[j + 1]
		var low := _loop(a.x, h)
		var high := _loop(b.x, h)
		var shade := col.lightened(tint * sin(j * 0.8)) if tint > 0.0 else col
		for i in low.size():
			var n := (i + 1) % low.size()
			var p := low[i] + Vector3.UP * a.y
			var q := low[n] + Vector3.UP * a.y
			var r := high[i] + Vector3.UP * b.y
			var s := high[n] + Vector3.UP * b.y
			k.tri(p, r, q, shade)
			k.tri(q, r, s, shade)


static func build(k: MeshKit, kind: String) -> bool:
	if not STRAIGHT.has(kind):
		return false
	_counter(k, kind)
	_island(k, kind)
	# For the hammer's picture and the ghost: still water and a few shells.
	_stream(k, kind, Color("4fa9ac"))
	for i in CafeBelt.COUNT[kind]:
		var place := CafeBelt.place_at(kind, float(i) / CafeBelt.COUNT[kind], 0.0)
		TidyLooks.bake(k, shell(), place)
	return true


static func _counter(k: MeshKit, kind: String) -> void:
	var h: float = STRAIGHT[kind]
	# Chubby feet, a teal belly with shells, and a honey coloured rim you want to lean on.
	for p: Vector3 in _loop(0.80, h, 6):
		k.blob(p + Vector3.UP * 0.055, Vector3(0.085, 0.07, 0.085), Color("6d463b"), 5, 10)
	_turned(k, [Vector2(0.78, 0.09), Vector2(0.90, 0.10), Vector2(0.945, 0.16), Vector2(0.95, 0.60), Vector2(0.92, 0.69), Vector2(0.86, 0.71)], h, MINT.darkened(0.12), 0.0)
	var round_ := _loop(0.955, h, 9)
	for i in round_.size():
		var p := round_[i]
		var n := round_[(i + 1) % round_.size()]
		if p.distance_to(n) < 0.05:
			continue
		var mid := (p + n) * 0.5
		var face := (n - p).cross(Vector3.UP).normalized()
		if face.dot(mid - Vector3(clampf(mid.x, -h, h), 0, 0)) < 0.0:
			face = -face
		var turn := Basis(Vector3.UP, atan2(face.x, face.z))
		k.rod(p + Vector3.UP * 0.15 - face * 0.01, p + Vector3.UP * 0.62 - face * 0.01, 0.020, 0.020, 7, MINT.lightened(0.14))
		CafeLooks.scallop(k, mid + Vector3.UP * 0.31 + face * 0.004, 0.115, 0.014, Color("fdeccb"), turn)
	_turned(k, [Vector2(0.84, 0.69), Vector2(1.03, 0.695), Vector2(1.13, 0.725), Vector2(OUT, 0.762), Vector2(1.135, 0.792), Vector2(1.09, TOP), Vector2(0.86, TOP), Vector2(0.825, 0.806), Vector2(0.806, 0.79), Vector2(0.806, 0.70)], h, HONEY, 0.04)
	for r: float in [0.905, 0.985, 1.065]:
		_turned(k, [Vector2(r + 0.0045, TOP - 0.001), Vector2(r, TOP + 0.003), Vector2(r - 0.0045, TOP - 0.001)], h, WOOD.lightened(0.10), 0.0)
	# A copper lip on both banks, so nothing spills.
	_turned(k, [Vector2(0.836, 0.798), Vector2(0.832, 0.816), Vector2(0.818, 0.822), Vector2(0.804, 0.814), Vector2(0.800, 0.795)], h, Color("d98f5c"), 0.0)
	_turned(k, [Vector2(0.402, 0.70), Vector2(0.402, 0.795), Vector2(0.394, 0.814), Vector2(0.380, 0.820), Vector2(0.366, 0.812), Vector2(0.360, 0.79)], h, Color("d98f5c"), 0.0)


static func _stream(k: MeshKit, kind: String, col: Color) -> void:
	_turned(k, [Vector2(0.81, WATER), Vector2(0.39, WATER)], STRAIGHT[kind], col, 0.0)


## The water itself, with how far along it is for the shader.
static func stream(kind: String) -> ArrayMesh:
	var key := "stream" + kind
	if not _mesh.has(key):
		var h: float = STRAIGHT[kind]
		var verts := PackedVector3Array()
		var uvs := PackedVector2Array()
		var norms := PackedVector3Array()
		var steps := 96
		var length := 4.0 * h + TAU * REACH
		for i in steps:
			var quad: Array = []
			for j in 2:
				for side in 2:
					var t := float(i + j) / steps
					var at := CafeBelt.place_at(kind, t, 0.0)
					quad.append([at * Vector3(0, WATER - CafeBelt.FLOAT, lerpf(-0.215, 0.215, side)), Vector2(t * length, side)])
			for n: int in [0, 2, 1, 1, 2, 3]:
				verts.append(quad[n][0])
				uvs.append(quad[n][1])
				norms.append(Vector3.UP)
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = norms
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		_mesh[key] = mesh
	return _mesh[key]


## Moss, pebbles and flowers, and a big shell with a pearl where the water comes from.
static func _island(k: MeshKit, kind: String) -> void:
	var h: float = STRAIGHT[kind]
	_turned(k, [Vector2(0.372, 0.70), Vector2(0.366, 0.80), Vector2(0.33, 0.845), Vector2(0.25, 0.885), Vector2(0.12, 0.905), Vector2(0.001, 0.91)], h, MOSS, 0.05)
	var spots := _loop(0.29, h, 5)
	for i in spots.size():
		var p := spots[i] + Vector3(0.02 * sin(i * 2.1), 0.868, 0.02 * cos(i * 1.7))
		if i % 3 == 0:
			k.blob(p, Vector3(0.050, 0.034, 0.042), Color("b9b2a6").lightened(0.06 * (i % 2)), 5, 9)
		elif i % 3 == 1:
			k.blob(p, Vector3(0.062, 0.034, 0.058), MOSS.lightened(0.10), 5, 10)
	for i in spots.size():
		if i % 2 == 1:
			var kinds := ["daisy", "tulip", "bluebell", "poppy"]
			Plants.flower(k, kinds[(i / 2) % 4], spots[i] * Vector3(0.80, 0, 0.80) + Vector3(0, 0.875, 0) if h == 0.0 else spots[i] * Vector3(1, 0, 0.72) + Vector3(0, 0.875, 0), 0.42 + 0.06 * (i % 3), i * 1.7)
	if h > 0.0:
		for i in 9:
			var x := -1.40 + i * 0.35
			if absf(absf(x) - 0.86) > 0.20:
				Plants.flower(k, ["poppy", "daisy", "bluebell", "tulip", "daisy"][i % 5], Vector3(x, 0.895, 0.05 * sin(i * 2.3)), 0.44 + 0.05 * (i % 3), i * 2.1)
			k.blob(Vector3(x + 0.16, 0.893, -0.06 * cos(i * 1.9)), Vector3(0.085, 0.030, 0.070), MOSS.lightened(0.08 + 0.05 * (i % 2)), 5, 11)
	for x: float in ([0.0] if h == 0.0 else [-0.86, 0.86]):
		var at := Vector3(x, 0.955, 0)
		CafeLooks.scallop(k, at + Vector3(0, -0.055, -0.045), 0.19, 0.022, Color("f6b7a4"), Basis(Vector3.RIGHT, -0.30))
		CafeLooks.scallop(k, at + Vector3(0, -0.050, 0.095), 0.15, 0.018, Color("f9cbbb"), Basis(Vector3.RIGHT, -PI * 0.5 + 0.12) * Basis(Vector3.UP, PI))
		k.blob(at + Vector3(0, 0.030, 0.010), Vector3.ONE * 0.062, MeshKit.glow(Color("ffe9c4"), 0.16), 9, 16)


# ------------------------------------------------------------------ what floats

## Half a walnut, open at the top, its middle where the stream is. Along X it's longer.
static func shell() -> ArrayMesh:
	return _cached("shell", func(k: MeshKit) -> void: _half(k, false))


static func lid() -> ArrayMesh:
	return _cached("lid", func(k: MeshKit) -> void: _half(k, true))


static func _half(k: MeshKit, over: bool) -> void:
	var up := 1.0 if over else -1.0
	var rim := 0.045
	var rows := 7
	var sides := 26
	var point := func(i: int, j: int, inner: float) -> Vector3:
		var t := PI * 0.5 * i / rows
		var a := TAU * j / sides
		var bump := 1.0 + (0.030 * sin(a * 9.0 + i * 1.1) * sin(t * 2.0) if inner == 1.0 else 0.0)
		var tip := 1.0 + 0.07 * pow(absf(cos(a)), 12.0)
		# The lower half is a boat with a floor, so the stream stays outside.
		var deep := 0.100 if over else (0.085 if inner == 1.0 else 0.020)
		return Vector3(cos(a) * cos(t) * 0.212 * bump * inner * tip, rim + up * sin(t) * deep * inner, sin(a) * cos(t) * 0.168 * bump * inner)
	for i in rows:
		for j in sides:
			var n := (j + 1) % sides
			var shade := NUT.darkened(0.05 + 0.07 * sin(j * 2.17 + i * 1.3)).lightened(0.05 if over else 0.0)
			k.quad_out(point.call(i, j, 1.0), point.call(i, n, 1.0), point.call(i + 1, n, 1.0), point.call(i + 1, j, 1.0), shade, Vector3(0, rim, 0))
			# The smooth inside, seen when it's open.
			var p: Vector3 = point.call(i, j, 0.90)
			var q: Vector3 = point.call(i, n, 0.90)
			var r: Vector3 = point.call(i + 1, n, 0.90)
			var s: Vector3 = point.call(i + 1, j, 0.90)
			var pale := Color("e6c08c").lightened(0.05 * float(i % 2))
			var away := Vector3(0, rim + up * 0.6, 0)
			k.tri_out(p, q, r, pale, away)
			k.tri_out(p, r, s, pale, away)
	_rim(k, Vector2(0.201, 0.160), rim, 0.0125, Color("8a5a34"), sides)
	if not over:
		# The hinge.
		for x: float in [-0.045, 0.045]:
			k.blob(Vector3(x, rim + 0.004, -0.168), Vector3(0.022, 0.016, 0.016), Color("d98f5c"), 5, 9)
		return
	# The crest a walnut has from end to end.
	var crest: Array[Vector3] = []
	for i in 15:
		var a := PI * i / 14.0
		crest.append(Vector3(cos(a) * 0.222, rim + sin(a) * 0.101, 0))
	Homely._path(k, crest, 0.0085, NUT.darkened(0.22))
	k.blob(Vector3(0, rim + 0.107, 0), Vector3(0.022, 0.018, 0.020), Color("8a5a34"), 5, 9)


## A closed round edge, longer one way.
static func _rim(k: MeshKit, r: Vector2, y: float, tube: float, col: Color, sides: int) -> void:
	var ring := func(j: int, u: int) -> Vector3:
		var a := TAU * j / sides
		var b := TAU * u / 6.0
		var tip := 1.0 + 0.07 * pow(absf(cos(a)), 12.0)
		var out := Vector3(cos(a) * r.y, 0, sin(a) * r.x).normalized()
		return Vector3(cos(a) * r.x * tip, y, sin(a) * r.y) + out * cos(b) * tube + Vector3.UP * sin(b) * tube
	for j in sides:
		var a := TAU * (j + 0.5) / sides
		var mid := Vector3(cos(a) * r.x, y, sin(a) * r.y)
		for u in 6:
			k.quad_out(ring.call(j, u), ring.call(j + 1, u), ring.call(j + 1, u + 1), ring.call(j, u + 1), col, mid)


## A few flowers for a shell with nothing in it.
static func flowers(n: int) -> ArrayMesh:
	return _cached("flowers%d" % (n % 3), func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0.028, 0), Vector3(0.150, 0.026, 0.112), MOSS.darkened(0.06), 5, 14)
		var kinds: Array = [["daisy", "poppy", "daisy"], ["bluebell", "daisy", "tulip"], ["poppy", "sunflower", "bluebell"]][n % 3]
		for i in 3:
			Plants.flower(k, kinds[i], Vector3(-0.075 + 0.075 * i, 0.036, 0.030 * (1 - 2 * (i % 2))), 0.25 + 0.03 * i, i * 2.2 + n))


## The little stars of today's fish, over a plate in a shell.
static func sparks() -> ArrayMesh:
	return _cached("sparks", func(k: MeshKit) -> void:
		for i in 4:
			var a := i * TAU / 4.0 + 0.5
			CafeFresh._star(k, Vector3(cos(a) * 0.125, 0.150 + 0.022 * (i % 2), sin(a) * 0.095), 0.030 - 0.005 * (i % 2)))


## A plate and what's on it, the size a shell carries.
static func dish(item: String) -> ArrayMesh:
	return _cached("dish:" + item, func(k: MeshKit) -> void:
		var at := Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * PLATE), Vector3(0, 0.040, 0.006))
		TidyLooks.bake(k, CafeLooks.plate(CafeLooks.soup(item)), at)
		var food := CafeLooks.food(item)
		if food != null:
			TidyLooks.bake(k, food, at)
			return
		var whole: Mesh = KitchenLooks.plate_mesh(item) if Items.LIST[item].has("dish") else Items.mesh_of(item)
		var box := whole.get_aabb()
		var size := 0.235 / maxf(box.get_longest_axis_size(), 0.01)
		TidyLooks.bake(k, whole, Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * size), Vector3(0, 0.066, 0.006) - Vector3(box.get_center().x, box.position.y, box.get_center().z) * size)))


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, _cached("body" + p.kind, func(k: MeshKit) -> void:
		_counter(k, p.kind)
		_island(k, p.kind)))
	base._mesh(root, stream(p.kind), water()).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var h: float = STRAIGHT[p.kind]
	for x: float in ([0.0] if h == 0.0 else [-h, h]):
		KitchenLooks._round_shape(body, Vector3(x, TOP * 0.5, 0), 1.12, TOP)
	if h > 0.0:
		base._block(body, Vector3(0, TOP * 0.5, 0), Vector3(h * 2.0, TOP, 2.24))
	for x: float in ([0.0] if h == 0.0 else [-0.86, 0.86]):
		var light := OmniLight3D.new()
		light.light_color = Color("ffdca6")
		light.omni_range = 3.4
		light.light_energy = 0.34
		light.position = Vector3(x, 1.18, 0.05)
		light.distance_fade_enabled = true
		light.distance_fade_begin = 16.0
		light.distance_fade_length = 6.0
		root.add_child(light)
