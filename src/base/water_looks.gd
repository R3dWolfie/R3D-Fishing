class_name WaterLooks
## Rounded vessels, jars, and the small things that show where the water goes.

const OAK := Color("a96543")
const HONEY := Color("d98f55")
const BRASS := Color("dfa753")
const DARK := Color("624038")
const COPPER := Color("c46f43")
const TEAL := Color("428b88")
const CREAM := Color("fff0cf")
const SEA := Color("659d78")
const BLUE := Color("49aebd")

static var _meshes: Dictionary = {}
static var _mat: Dictionary = {}
static var _effects: Dictionary = {}


static func build(k: MeshKit, kind: String) -> void:
	match kind:
		"barrel", "water_tank":
			_barrel(k, kind == "water_tank")
		"sun_still":
			_sun(k)
		"kettle_still":
			_kettle(k)
		"water_filter":
			_filter(k)


static func _profile(k: MeshKit, at: Vector3, rims: Array, col: Color, sides := 16, staves := false) -> void:
	for i in range(rims.size() - 1):
		var a: Vector2 = rims[i]
		var b: Vector2 = rims[i + 1]
		var inside := at + Vector3.UP * (a.x + b.x) * 0.5
		for side in sides:
			var t := TAU * side / sides
			var u := TAU * (side + 1) / sides
			var da := Vector3(sin(t), 0, cos(t))
			var db := Vector3(sin(u), 0, cos(u))
			var tint := col.lightened(0.045 * sin(side * 2.12) + 0.047 * cos(side * 4.03)) if staves else col
			k.quad_out(at + da * a.y + Vector3.UP * a.x, at + db * a.y + Vector3.UP * a.x,
				at + db * b.y + Vector3.UP * b.x, at + da * b.y + Vector3.UP * b.x, tint, inside)


static func _ring(k: MeshKit, at: Vector3, wide: float, high: float, col: Color, sides := 16) -> void:
	_profile(k, at, [Vector2(-high, wide - 0.025), Vector2(-high * 0.62, wide), Vector2(high * 0.62, wide), Vector2(high, wide - 0.025)], col, sides)


static func _tube(k: MeshKit, points: Array, r: float, col: Color) -> void:
	var rim: Array[Vector3] = []
	var side := Vector3.ZERO
	const SIDES := 9
	for i in points.size():
		var at: Vector3 = points[i]
		var axis: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		side = (side - axis * side.dot(axis)).normalized()
		if side == Vector3.ZERO:
			side = axis.cross(Vector3.UP if absf(axis.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := axis.cross(side)
		var next: Array[Vector3] = []
		for j in SIDES:
			var turn := TAU * j / SIDES
			next.append(at + (side * cos(turn) + up * sin(turn)) * r)
		if i > 0:
			var inside: Vector3 = points[i - 1].lerp(at, 0.5)
			for j in SIDES:
				var n := (j + 1) % SIDES
				k.quad_out(rim[j], rim[n], next[n], next[j], col, inside)
		if i == 0 or i == points.size() - 1:
			var inside := at + axis * (r if i == 0 else -r)
			for j in SIDES:
				k.tri_out(at, next[j], next[(j + 1) % SIDES], col, inside)
		rim = next


static func _tap(k: MeshKit, at: Vector3) -> void:
	k.rod(at - Vector3(0, 0, 0.04), at + Vector3(0, 0, 0.045), 0.078, 0.067, 12, BRASS)
	_tube(k, [at, at + Vector3(0, 0, 0.13), at + Vector3(0, -0.035, 0.19), at + Vector3(0, -0.09, 0.19)], 0.040, BRASS)
	k.rod(at + Vector3(0, 0.018, 0.105), at + Vector3(0, 0.085, 0.105), 0.026, 0.024, 8, DARK)
	k.blob(at + Vector3(0, 0.09, 0.105), Vector3(0.097, 0.028, 0.032), Color("ae5945"), 5, 10)


static func _barrel(k: MeshKit, big: bool) -> void:
	var r := 0.625 if big else 0.42
	var foot := 0.24 if big else 0.045
	var tall := 1.37 if big else 0.94
	for i in (4 if big else 3):
		var a := i * TAU / (4.0 if big else 3.0) + 0.72
		var at := Vector3(sin(a), 0, cos(a)) * (r * 0.72)
		k.blob(at + Vector3.UP * (foot * 0.48 + 0.02), Vector3(r * 0.17, foot * 0.84, r * 0.19), DARK, 5, 9)
	_profile(k, Vector3.ZERO, [Vector2(foot, r * 0.75), Vector2(foot + 0.075, r * 0.87),
		Vector2(tall * 0.46, r), Vector2(tall * 0.67, r * 0.985), Vector2(tall - 0.065, r * 0.87),
		Vector2(tall, r * 0.82)], OAK, 20, true)
	for t: float in [0.25, 0.75]:
		_ring(k, Vector3.UP * lerpf(foot, tall, t), r * (0.957 if t < 0.5 else 1.0), 0.039, BRASS.darkened(0.14), 20)
		for i in 10:
			var a := i * TAU / 10.0
			var n := Vector3(sin(a), 0, cos(a))
			k.blob(Vector3.UP * lerpf(foot, tall, t) + n * r * (0.96 if t < 0.5 else 1.005),
				Vector3.ONE * 0.021, BRASS.lightened(0.23), 4, 7)
	_profile(k, Vector3.UP * tall, [Vector2(-0.035, r * 0.855), Vector2(0.0, r * 0.897),
		Vector2(0.042, r * 0.89), Vector2(0.06, r * 0.82), Vector2(0.035, r * 0.76),
		Vector2(-0.10, r * 0.76)], HONEY, 20, true)
	if big:
		_profile(k, Vector3.UP * tall, [Vector2(0.019, r * 0.795), Vector2(0.081, r * 0.79),
			Vector2(0.115, r * 0.60), Vector2(0.12, 0)], OAK.lightened(0.17), 20, true)
		k.blob(Vector3.UP * (tall + 0.136), Vector3(0.16, 0.07, 0.08), BRASS, 5, 10)
		_tap(k, Vector3(0, 0.43, r * 0.94))
		var gauge := Vector3(0.22, 0.95, 0.592)
		k.blob(gauge, Vector3(0.102, 0.39, 0.045), BRASS, 8, 12)
		k.blob(gauge + Vector3(0, 0, 0.043), Vector3(0.064, 0.335, 0.022), DARK, 8, 12)
		for j in 5:
			k.rod(Vector3(0.31, 0.69 + j * 0.13, 0.61), Vector3(0.37, 0.69 + j * 0.13, 0.60), 0.009, 0.009, 6, CREAM)
	else:
		# Turn the inner wall toward the opening so the hollow reads from above.
		for i in 20:
			var a := TAU * i / 20.0
			var b := TAU * (i + 1) / 20.0
			var da := Vector3(sin(a), 0, cos(a))
			var db := Vector3(sin(b), 0, cos(b))
			var inner := Vector3.UP * 0.55
			k.quad_out(da * 0.337 + Vector3.UP * 0.12, db * 0.337 + Vector3.UP * 0.12,
				db * 0.345 + Vector3.UP * 0.976, da * 0.345 + Vector3.UP * 0.976,
				DARK.lightened(0.055 * (i % 3)), inner + (da + db) * 0.4)
		_profile(k, Vector3.UP * 0.08, [Vector2(0, 0.32), Vector2(0.015, 0)], DARK, 20)
		for s: float in [-1.0, 1.0]:
			var x := s * 0.415
			_tube(k, [Vector3(x, 0.7, -0.12), Vector3(x + s * 0.05, 0.65, -0.095),
				Vector3(x + s * 0.07, 0.59, 0), Vector3(x + s * 0.05, 0.65, 0.095),
				Vector3(x, 0.7, 0.12)], 0.024, CREAM.darkened(0.28))


static func _jar_base(k: MeshKit, at: Vector3, r: float) -> void:
	_profile(k, at, [Vector2(0, r * 0.75), Vector2(0.03, r), Vector2(0.067, r * 0.91),
		Vector2(0.07, 0)], DARK, 14)
	_ring(k, at + Vector3.UP * 0.37, r * 0.69, 0.034, BRASS, 14)
	k.rod(at + Vector3(0, 0.374, 0), at + Vector3(0, 0.425, 0), r * 0.59, r * 0.54, 12, HONEY)


static func _sun(k: MeshKit) -> void:
	var pan := Vector3(-0.23, 0.0, 0)
	for i in 3:
		var a := i * TAU / 3.0 + 0.1
		var at := pan + 0.42 * Vector3(cos(a), 0.09, sin(a))
		k.blob(at + Vector3.UP * 0.047, Vector3(0.125, 0.11, 0.112), DARK, 5, 9)
	_profile(k, pan, [Vector2(0.105, 0.37), Vector2(0.15, 0.49), Vector2(0.22, 0.55),
		Vector2(0.31, 0.55), Vector2(0.37, 0.52), Vector2(0.39, 0.475), Vector2(0.35, 0.445),
		Vector2(0.225, 0.37), Vector2(0.205, 0)], TEAL, 20, true)
	_ring(k, pan + Vector3.UP * 0.285, 0.557, 0.026, BRASS, 20)
	var loop: Array[Vector3] = []
	for i in 21:
		var a := TAU * i / 20.0
		var v := Vector3(cos(a), 0, sin(a)) * 0.53
		var at := pan + v + Vector3.UP * (0.543 - v.x * 0.37)
		loop.append(at)
		if i in [1, 8, 13, 18]:
			k.rod(at - Vector3.UP * (at.y - 0.35), at, 0.036, 0.026, 8, BRASS)
	_tube(k, loop, 0.024, BRASS)
	_tube(k, [Vector3(0.27, 0.36, 0.02), Vector3(0.36, 0.38, 0.02),
		Vector3(0.46, 0.405, 0.04), Vector3(0.62, 0.43, 0.04)], 0.033, COPPER)
	_jar_base(k, Vector3(0.62, 0, 0.04), 0.217)
	# A little spoon-shaped rain catch in the lid of the jar.
	_profile(k, Vector3(0.62, 0.43, 0.04), [Vector2(0, 0.065), Vector2(0.034, 0.14),
		Vector2(0.068, 0.187), Vector2(0.084, 0.177), Vector2(0.04, 0.123), Vector2(0.012, 0.045)], TEAL.lightened(0.13), 16)


static func _kettle(k: MeshKit) -> void:
	var pot := Vector3(-0.27, 0.0, 0)
	for i in 8:
		var a := i * TAU / 8.0
		var p := pot + Vector3(cos(a) * 0.43, 0.13, sin(a) * 0.43)
		k.blob(p, Vector3(0.19, 0.13 + 0.016 * sin(i * 4.7), 0.17), Color("78635a").lightened(i % 3 * 0.06), 5, 9)
	for a: float in [0.25, 2.35, 4.45]:
		var v := Vector3(cos(a), 0, sin(a))
		k.rod(pot + v * 0.40 + Vector3.UP * 0.19, pot + v * 0.36 + Vector3.UP * 0.65, 0.053, 0.049, 8, DARK)
	for a: float in [-0.46, 0.44]:
		k.rod(pot + Vector3(-0.22, 0.17, a * 0.25), pot + Vector3(0.24, 0.19, -a * 0.22), 0.067, 0.055, 8, OAK)
	_profile(k, pot, [Vector2(0.49, 0), Vector2(0.51, 0.27), Vector2(0.59, 0.40),
		Vector2(0.72, 0.469), Vector2(0.9, 0.48), Vector2(1.03, 0.44), Vector2(1.17, 0.33),
		Vector2(1.22, 0.25), Vector2(1.24, 0)], COPPER, 20, true)
	_ring(k, pot + Vector3.UP * 0.68, 0.447, 0.027, COPPER.lightened(0.23), 20)
	_ring(k, pot + Vector3.UP * 1.205, 0.28, 0.022, BRASS, 20)
	k.blob(pot + Vector3.UP * 1.27, Vector3(0.103, 0.072, 0.103), DARK, 6, 12)
	var handle: Array[Vector3] = []
	for i in 11:
		var a := PI * i / 10.0
		handle.append(pot + Vector3(cos(a) * 0.43, 1.022 + sin(a) * 0.42, -0.072))
	_tube(k, handle, 0.027, DARK)
	k.blob(pot + Vector3(0, 1.429, -0.072), Vector3(0.16, 0.042, 0.048), HONEY, 7, 12)
	var curl: Array[Vector3] = [Vector3(0.0, 1.055, 0.32), Vector3(0.21, 1.15, 0.34), Vector3(0.38, 1.16, 0.32)]
	for i in 40:
		var a := i * TAU / 13.0
		curl.append(Vector3(0.55 + sin(a) * 0.17, 1.15 - i * 0.016, 0.16 + cos(a) * 0.16))
	curl.append(Vector3(0.58, 0.433, 0.25))
	_tube(k, curl, 0.038, COPPER.lightened(0.21))
	_jar_base(k, Vector3(0.58, 0, 0.25), 0.22)
	k.blob(Vector3(-0.32, 0.84, 0.472), Vector3(0.097, 0.215, 0.024), BRASS, 8, 12)
	k.blob(Vector3(-0.32, 0.84, 0.492), Vector3(0.062, 0.17, 0.014), DARK, 8, 12)


static func _filter(k: MeshKit) -> void:
	for x: float in [-0.49, 0.49]:
		for z: float in [-0.33, 0.32]:
			var shoe := Vector3(x * 1.12, 0.09, z * 1.22)
			k.blob(shoe, Vector3(0.145, 0.095, 0.14), DARK, 5, 9)
			k.rod(shoe + Vector3.UP * 0.02, Vector3(x * 0.78, 1.70, z * 0.78), 0.067, 0.045, 9, TEAL.darkened(0.17))
	for y: float in [0.22, 1.65]:
		k.blob(Vector3(0, y, 0), Vector3(0.56, 0.125, 0.42), HONEY, 6, 14)
		k.blob(Vector3(0, y + 0.041, 0.05), Vector3(0.53, 0.08, 0.391), TEAL, 6, 14)
	var tube := Vector3(-0.17, 0, 0.04)
	for y: float in [0.48, 1.42]:
		_profile(k, tube + Vector3.UP * y, [Vector2(-0.07, 0.23), Vector2(-0.052, 0.29),
			Vector2(0.03, 0.29), Vector2(0.08, 0.23), Vector2(0.081, 0)], BRASS, 18)
	for a: float in [0.3, 2.45, 4.55]:
		var v := tube + 0.269 * Vector3(cos(a), 0, sin(a))
		k.rod(v + Vector3.UP * 0.47, v + Vector3.UP * 1.44, 0.024, 0.024, 8, COPPER)
	_tube(k, [Vector3(-0.17, 0.40, 0.04), Vector3(-0.17, 0.25, 0.04), Vector3(-0.35, 0.16, -0.11),
		Vector3(-0.57, 0.16, -0.21), Vector3(-0.63, 0.02, -0.24)], 0.066, BRASS)
	_tube(k, [Vector3(-0.17, 1.49, 0.04), Vector3(-0.17, 1.61, 0.04), Vector3(-0.03, 1.73, 0.04),
		Vector3(0.29, 1.73, 0.04), Vector3(0.42, 1.55, 0.04), Vector3(0.42, 1.22, 0.04)], 0.048, COPPER)
	k.blob(Vector3(0.42, 1.09, 0.02), Vector3(0.192, 0.212, 0.18), TEAL, 7, 14)
	k.rod(Vector3(0.42, 1.09, 0.14), Vector3(0.42, 1.09, 0.205), 0.102, 0.09, 12, BRASS)
	k.blob(Vector3(0.42, 1.09, 0.21), Vector3(0.059, 0.05, 0.022), Color("e8ac62"), 6, 10)
	k.rod(Vector3.UP * 1.68, Vector3.UP * 1.77, 0.102, 0.082, 12, DARK)
	_ring(k, Vector3.UP * 1.759, 0.095, 0.025, BRASS, 12)
	_jar_base(k, Vector3(0.40, 0.24, 0.10), 0.184)
	_tap(k, Vector3(0.37, 0.38, 0.31))


static func furnish(base: Base, p: Base.Piece, root: Node3D) -> void:
	if Net.dedicated:
		return
	match p.kind:
		"barrel":
			p.parts["fresh"] = _liquid(base, root, "barrel", Vector3.UP * 0.095, 0.34, BLUE)
		"water_tank":
			var gauge := Vector3(0.22, 0.62, 0.663)
			p.parts["fresh"] = _liquid(base, root, "gauge", gauge, 0.050, BLUE)
			_glass(base, root, "tank_glass", gauge + Vector3(0, 0.309, 0.026), func(k: MeshKit) -> void:
				k.blob(Vector3.ZERO, Vector3(0.061, 0.331, 0.046), Color.WHITE, 10, 14))
		"sun_still":
			_glass(base, root, "lid", Vector3(-0.23, 0.543, 0), _lid)
			_jar(base, p, root, Vector3(0.62, 0, 0.04), 0.217)
			p.parts["brine"] = _liquid(base, root, "basin", Vector3(-0.23, 0.211, 0), 0.427, SEA)
			p.parts["salt"] = base._mesh(root, _mesh("still_salt", _salt))
			p.parts.salt.position = Vector3(-0.23, 0.215, 0)
			p.parts["steam"] = _effect(root, Vector3(-0.23, 0.543, 0), 0, 12)
			p.parts["catch"] = _effect(root, Vector3(0.62, 0.46, 0.04), 4, 5)
		"kettle_still":
			_jar(base, p, root, Vector3(0.58, 0, 0.25), 0.22)
			p.parts["brine"] = _liquid(base, root, "kettle_level", Vector3(-0.32, 0.68, 0.51), 0.049, SEA)
			p.parts["steam"] = _effect(root, Vector3(-0.27, 1.29, 0.01), 1, 10)
			p.parts["fire"] = _effect(root, Vector3(-0.27, 0.21, 0.025), 2, 13)
			var warmth := base._glow(root, Vector3(-0.25, 0.39, 0.23), Color("ffbc6a"), 3.1, 1.65)
			warmth.distance_fade_begin = 18.0
			warmth.distance_fade_length = 9.0
			p.parts["warmth"] = warmth
			for i in Waterworks.WOOD:
				var log_at := Vector3(-0.61 + i * 0.084, 0.13 + (i % 2) * 0.08, -0.37)
				var fuel := base._mesh(root, _mesh("kettle_wood", _log))
				fuel.position = log_at
				fuel.rotation.y = 0.3 + i * 0.18
				p.parts["wood%d" % i] = fuel
			p.parts["catch"] = _effect(root, Vector3(0.58, 0.43, 0.25), 4, 4)
		"water_filter":
			_jar(base, p, root, Vector3(0.40, 0.24, 0.10), 0.184)
			_glass(base, root, "filter_glass", Vector3(-0.17, 0.0, 0.04), func(k: MeshKit) -> void:
				_profile(k, Vector3.ZERO, [Vector2(0.51, 0.245), Vector2(0.56, 0.258),
					Vector2(1.36, 0.258), Vector2(1.42, 0.245)], Color.WHITE, 18))
			for i in 3:
				var layer := base._mesh(root, _mesh("media%d" % i, _filter_media.bind(i)))
				var mat := StandardMaterial3D.new()
				mat.vertex_color_use_as_albedo = true
				layer.material_override = mat
				layer.position = Vector3(-0.17, 0.57 + i * 0.235, 0.04)
				p.parts["media%d" % i] = layer
			p.parts["steam"] = _effect(root, Vector3(-0.17, 0.61, 0.04), 3, 14)
			var stop := minf(0.0, -p.pos.y - 0.35)
			if stop < -0.06:
				var k := MeshKit.new()
				var a := Vector3(-0.63, 0.025, -0.24)
				var b := Vector3(-0.68, stop, -0.37)
				_tube(k, [a, a.lerp(b, 0.25) + Vector3(-0.07, 0.0, 0), b], 0.054, TEAL.darkened(0.22))
				_ring(k, b, 0.098, 0.07, BRASS, 10)
				base._mesh(root, k.commit())


## Little white heaps round the rim of the basin, where the water dried up.
static func _salt(k: MeshKit) -> void:
	for i in 7:
		var a := i * TAU / 7.0 + 0.3
		var at := Vector3(sin(a), 0, cos(a)) * (0.27 + 0.05 * (i % 2))
		k.blob(at, Vector3(0.085, 0.05 + 0.02 * (i % 3), 0.075), Color("fffaf0").darkened(0.03 * (i % 2)), 5, 9)
		k.blob(at + Vector3(0.05, 0.01, 0.04), Vector3(0.035, 0.03, 0.035), Color("f3ece0"), 4, 7)


static func _log(k: MeshKit) -> void:
	k.rod(Vector3(0, 0, -0.115), Vector3(0, 0, 0.12), 0.049, 0.058, 9, OAK)
	k.rod(Vector3(0, 0, 0.121), Vector3(0, 0, 0.125), 0.046, 0.045, 9, CREAM.darkened(0.21))


static func _filter_media(k: MeshKit, layer: int) -> void:
	var body := Color.WHITE.darkened(0.08)
	_profile(k, Vector3.ZERO, [Vector2(0, 0.174), Vector2(0.026, 0.201), Vector2(0.177, 0.201),
		Vector2(0.204, 0.179), Vector2(0.205, 0)], body, 18, layer == 1)
	for i in (30 if layer == 0 else 40):
		var a := i * 2.39996
		var out := Vector3(sin(a), 0, cos(a))
		var at := out * 0.195 + Vector3.UP * (0.032 + 0.145 * fposmod(i * 0.377, 1.0))
		var n := 0.014 + 0.011 * fposmod(i * 0.61, 1.0)
		var shade := Color.WHITE.darkened(0.10 + 0.29 * fposmod(i * 0.42, 1.0))
		if layer == 0:
			var sideways := out.cross(Vector3.UP) * 0.017
			k.rod(at - sideways, at + sideways + Vector3.UP * 0.006, 0.006, 0.006, 5, shade)
		else:
			k.blob(at, Vector3(n, n * 0.74, n), shade, 3, 6)


static func _lid(k: MeshKit) -> void:
	for i in 20:
		var a := TAU * i / 20.0
		var b := TAU * (i + 1) / 20.0
		var da := Vector3(cos(a), -cos(a) * 0.37, sin(a)) * 0.517
		var db := Vector3(cos(b), -cos(b) * 0.37, sin(b)) * 0.517
		k.tri_out(Vector3.ZERO, da, db, Color.WHITE, Vector3.DOWN)


static func _jar(base: Base, p: Base.Piece, root: Node3D, at: Vector3, r: float) -> void:
	_glass(base, root, "jar" + p.kind, at, func(k: MeshKit) -> void:
		_profile(k, Vector3.ZERO, [Vector2(0.047, r * 0.67), Vector2(0.071, r * 0.86), Vector2(0.14, r * 0.98),
			Vector2(0.252, r), Vector2(0.31, r * 0.91), Vector2(0.355, r * 0.66), Vector2(0.38, r * 0.65)], Color.WHITE, 16))
	p.parts["fresh"] = _liquid(base, root, "jar_water" + p.kind, at + Vector3.UP * 0.063, r * 0.815, BLUE)


static func _mesh(key: String, make: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var kit := MeshKit.new()
		make.call(kit)
		_meshes[key] = kit.commit()
	return _meshes[key]


static func _glass(base: Base, root: Node3D, key: String, at: Vector3, make: Callable) -> void:
	if not _mat.has("glass"):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/water_glass.gdshader")
		_mat["glass"] = m
	var glass := base._mesh(root, _mesh(key, make), _mat.glass)
	glass.position = at
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


static func _liquid(base: Base, root: Node3D, key: String, at: Vector3, r: float, col: Color) -> MeshInstance3D:
	var level := base._mesh(root, _mesh(key, func(k: MeshKit) -> void:
		_profile(k, Vector3.ZERO, [Vector2(0, r * 0.85), Vector2(0.17, r), Vector2(0.91, r),
			Vector2(1.0, r * 0.94), Vector2(1.001, 0)], Color.WHITE, 18)))
	if col == BLUE or col == SEA:
		if not _mat.has(col):
			var water := ShaderMaterial.new()
			water.shader = preload("res://shaders/vessel_water.gdshader")
			water.set_shader_parameter("tint", col)
			_mat[col] = water
		level.material_override = _mat[col]
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = col
		mat.roughness = 0.42
		level.material_override = mat
	level.position = at
	level.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return level


static func dress(p: Base.Piece) -> void:
	if not p.parts.has("fresh"):
		return
	var d := p.data
	var fresh := Waterworks.fills(p) / float(Waterworks.CAPACITY[p.kind])
	var level: MeshInstance3D = p.parts.fresh
	level.visible = fresh > 0.0
	match p.kind:
		"barrel":
			level.position.y = 0.102 + fresh * 0.81
			level.scale.y = 0.023
		"water_tank":
			level.scale.y = maxf(0.003, fresh * 0.62)
		_:
			level.scale.y = maxf(0.003, fresh * 0.272)
	var working: bool = d.get("working", false)
	if p.parts.has("brine"):
		var raw: MeshInstance3D = p.parts.brine
		var brine := clampf(float(d.get("brine", 0.0)) / Waterworks.BRINE, 0.0, 1.0)
		raw.visible = brine > 0.0
		raw.scale.y = maxf(0.003, brine * (0.13 if p.kind == "sun_still" else 0.31))
	if p.parts.has("salt"):
		var salt := clampf(float(d.get("salt", 0)) / 4.0, 0.0, 1.0)
		p.parts.salt.visible = salt > 0.0
		p.parts.salt.scale = Vector3(1.0, lerpf(0.6, 1.5, salt), 1.0)
	if p.parts.has("steam"):
		p.parts.steam.visible = working
	if p.parts.has("fire"):
		p.parts.fire.visible = working
		p.parts.warmth.visible = working
		for i in Waterworks.WOOD:
			p.parts["wood%d" % i].visible = i < int(d.get("wood", 0))
	if p.parts.has("catch"):
		p.parts.catch.visible = d.get("catching", false) if p.kind == "sun_still" else working
	if p.kind == "water_filter":
		var wear := 1.0 - clampf(float(d.get("media", 0.0)) / Waterworks.CARTRIDGE, 0.0, 1.0)
		for i in 3:
			var media: MeshInstance3D = p.parts["media%d" % i]
			var mat: StandardMaterial3D = media.material_override
			mat.albedo_color = ([Color("efd9b4"), Color("574c45"), Color("e0ad68")][i] as Color).lerp(Color("877051"), wear * 0.8)
			media.visible = wear < 1.0 or d.has("media")
			media.scale.y = 1.0 - 0.34 * wear


static func _effect(root: Node3D, at: Vector3, kind: int, count: int) -> MultiMeshInstance3D:
	if not _mat.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/water_parts.gdshader")
		m.set_shader_parameter("effect", kind)
		_mat[kind] = m
	if not _effects.has(count):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = QuadMesh.new()
		mm.instance_count = count
		for i in count:
			mm.set_instance_transform(i, Transform3D.IDENTITY)
		_effects[count] = mm
	var node := MultiMeshInstance3D.new()
	node.multimesh = _effects[count]
	node.material_override = _mat[kind]
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-1, -0.6, -1), Vector3(2, 2.5, 2))
	Settings.draw_until(node, 45.0)
	node.position = at
	node.hide()
	root.add_child(node)
	return node


static func hose(base: Base, from: Base.Piece, to: Base.Piece) -> MeshInstance3D:
	var gap := to.pos - from.pos
	var side := Vector3(-gap.z, 0.0, gap.x).normalized()
	var k := MeshKit.new()
	var a := _port(from)
	var b := _port(to)
	var count := maxi(4, ceili(a.distance_to(b) / 0.36))
	var path: Array[Vector3] = [a, a.lerp(b, 0.04) - Vector3.UP * 0.10]
	for i in range(1, count):
		var t := float(i) / count
		var floor := from.pos.lerp(to.pos, t)
		var at := a.lerp(b, t) + side * sin(t * PI) * 0.32
		var ground := base._surface_under(Vector3(at.x, floor.y, at.z))
		at.y = clampf(ground, floor.y - 0.42, floor.y + 0.42) + 0.055 + 0.17 * pow(absf(2.0 * t - 1.0), 7.0)
		path.append(at)
	path.append(b.lerp(a, 0.04) - Vector3.UP * 0.08)
	path.append(b)
	_tube(k, path, 0.032, Color("5b8978") if from.kind in Waterworks.MACHINES else COPPER)
	for at in [a, b]:
		k.blob(at, Vector3.ONE * 0.057, BRASS, 5, 10)
	var m := base._mesh(base.water, k.commit())
	Settings.draw_until(m, 95.0)
	return m


static func _port(p: Base.Piece) -> Vector3:
	var v: Vector3 = {
		"barrel": Vector3(0, 0.24, 0.405), "water_tank": Vector3(0, 0.43, 0.64),
		"sun_still": Vector3(0.62, 0.14, 0.24), "kettle_still": Vector3(0.58, 0.14, 0.46),
		"water_filter": Vector3(0.37, 0.34, 0.48), "sprinkler": Vector3(0, 0.11, 0.15),
		"garden_pump": Vector3(0, 0.27, 0.54), "grow_shelf": Vector3(0.86, 0.3, -0.22),
	}.get(p.kind, Vector3.UP * 0.2)
	return p.pos + v.rotated(Vector3.UP, p.yaw)


static func splash(parent: Node3D, at: Vector3, size: float) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = at
	root.scale = Vector3.ONE * size
	var drops := CPUParticles3D.new()
	drops.one_shot = true
	drops.explosiveness = 1.0
	drops.amount = 9
	drops.lifetime = 0.38
	drops.direction = Vector3.UP
	drops.spread = 57.0
	drops.gravity = Vector3(0, -6.5, 0)
	drops.initial_velocity_min = 0.55
	drops.initial_velocity_max = 1.55
	drops.mesh = _mesh("little_splash", func(k: MeshKit) -> void:
		k.blob(Vector3.ZERO, Vector3(0.027, 0.041, 0.027), MeshKit.glow(Color("bbebec"), 0.25), 4, 6))
	drops.material_override = Scenery.material()
	drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(drops)
	drops.finished.connect(root.queue_free)
	drops.restart()


static func ingredient(k: MeshKit, id: String) -> void:
	for i in 7:
		var a := i * 2.399
		var pos := Vector3(cos(a) * 0.27, -0.17 + (i % 3) * 0.125, sin(a) * 0.23)
		if id == "sea_salt":
			var col := CREAM.lerp(Color.WHITE, i / 7.0)
			k.box(pos, Vector3(0.21, 0.19, 0.21), col, Basis.from_euler(Vector3(a * 0.4, a, a * 0.18)))
		else:
			k.blob(pos, Vector3(0.18, 0.135, 0.19), Color("4e474a").lightened(i * 0.035), 4, 6)


static func season(k: MeshKit) -> void:
	for i in 8:
		var a := i * 2.399
		k.box(Vector3(cos(a) * 0.27 - 0.05, 0.042, sin(a) * 0.126), Vector3.ONE * 0.027,
			CREAM, Basis(Vector3.UP, a))
