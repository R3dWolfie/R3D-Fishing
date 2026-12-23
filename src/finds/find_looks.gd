class_name FindLooks
## Wicker, cork, tumbled glass and little things that have been at sea awhile.

const CUTS := {"pilot_kerchief": "bandana", "tide_cap": "bucket_hat"}
const WOOD := Color("88644c")
const HONEY := Color("d3a767")
const ROPE := Color("d5bd8d")
const GOLD := Color("e7bb60")
const DARK := Color("4f4236")
const SAND := Color("c8aa78")
const BOTTLE := Color("76c3a7")
static var _meshes: Dictionary = {}
static var _paint: ShaderMaterial
static var _glass: StandardMaterial3D


static func mesh(shape: Mesh, parent: Node3D, at := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = shape
	if _paint == null:
		_paint = Scenery.material()
	m.material_override = _paint
	m.position = at
	parent.add_child(m)
	return m


static func cached(key: String, draw: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var k := MeshKit.new()
		draw.call(k)
		_meshes[key] = k.commit()
	return _meshes[key]


static func trim(id: String, fig: Figure, kits: Dictionary) -> void:
	if id == "pilot_kerchief":
		var cloth: Soft = kits.torso
		var at := fig.body_at(0.35, 0.53, 0.056)
		cloth.ball(at, Vector3(0.021, 0.020, 0.011), GOLD)
		cloth.limb(at - Vector3(0.012, 0, 0), at + Vector3(0.012, 0, 0), 0.005, 0.005, DARK, true, 6)
	elif id == "tide_cap":
		var head: Soft = kits.face
		var t := fig.on_head(-0.22, 0.48, 0.16)
		head.ball(t.origin, Vector3(0.033, 0.03, 0.012), GOLD, t.basis, 7)
		head.ball(t * Vector3(0, 0.004, 0.012), Vector3(0.016, 0.015, 0.008), DARK, t.basis, 6)


static func item(k: MeshKit, id: String) -> bool:
	if id.begins_with("sea_glass_"):
		var i := FindData.GLASS.find(id.trim_prefix("sea_glass_"))
		if i < 0:
			return false
		glass_shard(k, Vector3.ZERO, FindData.GLASS_TONES[i], 1.0, 0.55)
	elif FindData.is_chart(id):
		chart(k)
	else:
		match id:
			"crab_pot": wicker(k)
			"drift_net": folded(k)
			"mermaid_purse": purse(k)
			"driftwood": driftwood(k)
			"sea_boot": boot(k)
			"charm_compass": compass(k)
			_: return false
	return true


static func furniture(k: MeshKit, id: String, preview := false) -> bool:
	match id:
		"sea_glass_lamp":
			k.blob(Vector3(0, 0.09, 0), Vector3(0.26, 0.10, 0.24), WOOD, 7, 14, 0.0, null, HONEY)
			k.rod(Vector3(0, 0.09, 0), Vector3(0, 0.63, 0), 0.084, 0.052, 9, HONEY)
			k.blob(Vector3(0, 0.59, 0), Vector3(0.14, 0.19, 0.14), MeshKit.glow(Color("ffc979"), 0.9), 7, 14)
			for i in 6:
				var a := TAU * i / 6.0
				var at := Vector3(cos(a) * 0.20, 0.56 + 0.035 * sin(a * 3.0), sin(a) * 0.20)
				var c: Color = FindData.GLASS_TONES[i]
				k.blob(at, Vector3(0.098, 0.225 - 0.019 * (i % 3), 0.098), MeshKit.glow(c, 0.54), 9, 11, 0.0, null, c.darkened(0.17))
				k.rod(at + Vector3.UP * 0.19, Vector3(0, 0.81, 0), 0.014, 0.018, 6, GOLD)
			k.blob(Vector3(0, 0.825, 0), Vector3(0.098, 0.048, 0.098), GOLD, 5, 12)
		"sea_glass_chime":
			k.blob(Vector3(0, 0.085, 0), Vector3(0.29, 0.096, 0.25), WOOD, 6, 13)
			for i in 9:
				var p := _hook(i / 9.0)
				var q := _hook((i + 1) / 9.0)
				k.rod(p, q, 0.045, 0.040, 7, HONEY)
				k.blob(p, Vector3.ONE * 0.046, HONEY, 5, 7)
			if preview:
				_pendants(k)
		"shell_table", "tide_stool":
			var w := 0.58 if id == "shell_table" else 0.32
			var h := 0.74 if id == "shell_table" else 0.47
			for i in 3:
				var a := i * TAU / 3.0 + 0.2
				var stride := Vector3(cos(a), 0, sin(a) * 0.72)
				k.rod(stride * w * 0.79 + Vector3.UP * 0.065, stride * w * 0.49 + Vector3.UP * h, 0.073, 0.098, 8, HONEY)
				k.blob(stride * w * 0.79 + Vector3.UP * 0.068, Vector3(0.079, 0.071, 0.079), WOOD, 6, 9)
			k.blob(Vector3.UP * h, Vector3(w, 0.098, w * 0.76), HONEY, 8, 18, 0.0, null, WOOD)
			# The ribs of a shell, fanning out from one side and lying on the curve of the top.
			for i in 7:
				var edge := Vector2(sin((i - 3) * 0.42) * 0.86, cos((i - 3) * 0.42) * 0.86)
				var rib: Array[Vector3] = []
				for j in 7:
					var on := Vector2(0, -0.72).lerp(edge, j / 6.0)
					rib.append(Vector3(on.x * w, h + 0.098 * sqrt(1.0 - on.length_squared()) - 0.001, on.y * w * 0.76))
				Homely._path(k, rib, 0.007, Color("b98359"))
		_:
			return false
	return true


static func _hook(t: float) -> Vector3:
	return Vector3(-0.18 + 0.44 * sin(t * PI * 0.80), 0.13 + 1.06 * t, 0.09 * sin(t * PI))


static func chime_pendants() -> ArrayMesh:
	return cached("pendants", _pendants)


static func _pendants(k: MeshKit) -> void:
	var top := _hook(1.0) - Vector3(0.02, 0.02, 0)
	k.rod(top, top - Vector3.UP * 0.11, 0.015, 0.015, 6, ROPE)
	var hub := top - Vector3.UP * 0.118
	k.blob(hub, Vector3(0.19, 0.037, 0.17), HONEY, 6, 12)
	for i in 6:
		var a := i * TAU / 6.0
		var start := hub + Vector3(0.14 * cos(a), -0.018, 0.13 * sin(a))
		var at := start - Vector3.UP * (0.19 + 0.075 * (i % 3))
		k.rod(start, at, 0.007, 0.007, 5, ROPE)
		glass_shard(k, at - Vector3.UP * 0.05, FindData.GLASS_TONES[i], 0.26, a)


static func chart(k: MeshKit) -> void:
	var cream := Color("efd192")
	k.rod(Vector3(-0.28, -0.10, 0), Vector3(0.24, 0.13, 0), 0.094, 0.079, 11, cream)
	k.rod(Vector3(-0.28, -0.10, 0.002), Vector3(-0.264, -0.094, 0.002), 0.062, 0.058, 10, WOOD)
	k.rod(Vector3(-0.04, 0.005, 0), Vector3(0.01, 0.027, 0), 0.102, 0.101, 12, Color("aa574d"))
	k.blob(Vector3(0.0, 0.041, 0.102), Vector3(0.07, 0.06, 0.017), Color("bd634f"), 5, 10)


static func glass_shard(k: MeshKit, at: Vector3, color: Color, size: float, angle: float) -> void:
	var turn := Basis(Vector3.FORWARD, angle) * Basis(Vector3.UP, angle * 0.55)
	var sample := MeshKit.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 71 + roundi(angle * 11.0)
	sample.blob(Vector3.ZERO, Vector3(0.139, 0.215, 0.074), color, 8, 12, 0.15, rng, color.darkened(0.15))
	for i in sample.verts.size():
		k.verts.append(at + (turn * sample.verts[i]) * size)
		k.norms.append(turn * sample.norms[i])
		k.cols.append(sample.cols[i])
	k.rod(at + turn * Vector3(-0.066, -0.055, 0.063) * size,
		at + turn * Vector3(-0.064, 0.091, 0.064) * size, 0.013 * size, 0.006 * size, 5, color.lightened(0.51))


static func wicker(k: MeshKit) -> void:
	var radii := [0.31, 0.43, 0.51, 0.53, 0.49, 0.44, 0.32, 0.22]
	var heights := [0.035, 0.065, 0.14, 0.25, 0.37, 0.48, 0.55, 0.58]
	for i in 18:
		var a := TAU * i / 18.0
		var turn := Vector3(cos(a), 0, sin(a))
		for row in heights.size() - 1:
			var p: Vector3 = turn * radii[row] + Vector3.UP * heights[row]
			var q: Vector3 = turn * radii[row + 1] + Vector3.UP * heights[row + 1]
			k.rod(p, q, 0.015, 0.016, 6, WOOD.lightened(0.05 * (i % 3)))
	for row in heights.size():
		var thickness := 0.024 if row in [0, 2, 5, 7] else 0.015
		for i in 36:
			var p := _weave(i, radii[row], heights[row], row)
			var q := _weave(i + 1, radii[row], heights[row], row)
			k.rod(p, q, thickness, thickness, 5, HONEY.lightened(0.04 * (i % 3)).darkened(0.12 * (row % 2)), false)
	for i in 12:
		var a := i * TAU / 12.0
		var r := Vector3(cos(a), 0, sin(a))
		k.rod(r * 0.22 + Vector3.UP * 0.58, r * 0.14 + Vector3.UP * 0.33, 0.014, 0.010, 5, ROPE)
	for i in 8:
		var x := (i - 3.5) * 0.075
		var reach := sqrt(maxf(0.31 ** 2 - x * x, 0.03))
		k.rod(Vector3(x, 0.055, -reach), Vector3(x, 0.055, reach), 0.014, 0.014, 6, HONEY)
	for side: float in [-1, 1]:
		k.rod(Vector3(side * 0.33, 0.49, 0.04), Vector3(0, 0.76, 0.06), 0.018, 0.019, 6, ROPE)
		k.blob(Vector3(side * 0.33, 0.48, 0.04), Vector3.ONE * 0.036, ROPE, 5, 8)
	k.blob(Vector3(0, 0.76, 0.06), Vector3.ONE * 0.044, ROPE, 6, 10)


static func _weave(i: int, r: float, h: float, row: int) -> Vector3:
	var a := i * TAU / 36.0
	var edge := r + (0.013 if (i + row) % 2 == 0 else -0.011)
	return Vector3(cos(a) * edge, h + 0.011 * sin(a * 6.0 + row), sin(a) * edge)


static func folded(k: MeshKit) -> void:
	for i in 8:
		var x := -0.27 + i * 0.075
		k.blob(Vector3(x, -0.06, 0), Vector3(0.059, 0.19 - 0.013 * (i % 4), 0.18), Color("85a69a"), 7, 12, 0.0, null, Color("506d6b"))
		k.rod(Vector3(x, 0.12, 0.04), Vector3(x + 0.025, -0.19, 0.10), 0.012, 0.012, 6, ROPE)
	k.blob(Vector3(-0.23, 0.15, 0.055), Vector3(0.105, 0.105, 0.12), Color("e39c56"), 7, 11)
	k.blob(Vector3(0.24, 0.14, 0.04), Vector3(0.10, 0.105, 0.12), Color("f1c085"), 7, 11)


static func buoy(k: MeshKit, color: Color) -> void:
	k.blob(Vector3(0, 0.03, 0), Vector3(0.22, 0.212, 0.22), color, 10, 14, 0.0, null, color.darkened(0.24))
	k.blob(Vector3(0, 0.12, 0), Vector3(0.208, 0.065, 0.208), Color("f6e1b0"), 6, 14)
	k.blob(Vector3(0, 0.202, 0), Vector3(0.108, 0.09, 0.108), color.lightened(0.12), 7, 12)
	k.rod(Vector3(0, -0.19, 0), Vector3(0, 0.29, 0), 0.026, 0.026, 7, ROPE)
	k.blob(Vector3(0, 0.292, 0), Vector3(0.05, 0.03, 0.048), ROPE, 5, 9)
	k.blob(Vector3(-0.078, 0.177, 0.13), Vector3(0.056, 0.038, 0.022), color.lightened(0.42), 5, 9)


static func bottle(parent: Node3D) -> Node3D:
	var root := Node3D.new()
	parent.add_child(root)
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.23, 0.74, 0.63, 0.63)
		_glass.roughness = 0.23
		_glass.render_priority = 3
		_glass.metallic = 0.05
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.rim_enabled = true
		_glass.rim = 0.53
	var shape := cached("bottle_glass", func(k: MeshKit) -> void:
		k.blob(Vector3(0, -0.015, 0), Vector3(0.178, 0.234, 0.153), BOTTLE, 12, 16)
		k.rod(Vector3(0, 0.114, 0), Vector3(0, 0.283, 0), 0.107, 0.070, 14, BOTTLE)
		k.blob(Vector3(0, 0.281, 0), Vector3(0.090, 0.046, 0.089), BOTTLE, 6, 14))
	mesh(shape, root).material_override = _glass
	mesh(cached("bottle_cork", func(k: MeshKit) -> void:
		k.blob(Vector3(0, 0.319, 0), Vector3(0.065, 0.057, 0.063), HONEY, 7, 12, 0.0, null, WOOD)
		k.blob(Vector3(0, -0.198, 0), Vector3(0.126, 0.034, 0.109), Color("499c88"), 6, 15)
		k.rod(Vector3(0, 0.249, 0), Vector3(0, 0.279, 0), 0.077, 0.087, 14, Color("61ae99"))
		k.rod(Vector3(-0.12, -0.075, 0.112), Vector3(-0.112, 0.087, 0.126), 0.009, 0.005, 6, Color("c2f0cd"))
		k.blob(Vector3(-0.105, 0.106, 0.113), Vector3(0.011, 0.025, 0.012), Color("c2f0cd"), 5, 7)
		k.rod(Vector3(0, 0.205, 0), Vector3(0, 0.222, 0), 0.082, 0.08, 12, ROPE)
		k.blob(Vector3(0.079, 0.215, 0.025), Vector3.ONE * 0.023, ROPE, 5, 9)), root)
	var paper := mesh(cached("bottle_paper", chart), root, Vector3(0, -0.07, 0))
	paper.scale = Vector3.ONE * 0.37
	paper.rotation.z = 1.32
	return root


static func chest_base(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.24, 0), Vector3(0.53, 0.26, 0.397), Color("9a6a4f"), 13, 24, 0.0, null, Color("614533"))
	k.blob(Vector3(0, 0.39, 0), Vector3(0.535, 0.095, 0.413), DARK, 6, 18)
	k.blob(Vector3(0, 0.42, 0), Vector3(0.452, 0.030, 0.33), Color("e8c172"), 5, 16)
	for i in 14:
		var a := i * TAU / 14.0
		var rim := Vector3(0.49 * cos(a), 0.395, 0.37 * sin(a))
		k.blob(rim, Vector3.ONE * 0.035, GOLD, 6, 8)
		var toe := Vector3(0.42 * cos(a), 0.14, 0.34 * sin(a))
		k.rod(toe, rim, 0.021, 0.022, 6, HONEY.darkened(0.12))
	for side: float in [-1, 1]:
		k.blob(Vector3(side * 0.35, 0.085, 0.21), Vector3(0.14, 0.085, 0.13), GOLD.darkened(0.26), 6, 12)
		k.blob(Vector3(side * 0.34, 0.085, -0.21), Vector3(0.14, 0.085, 0.13), GOLD.darkened(0.26), 6, 12)


static func chest_lid(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.025, 0), Vector3(0.544, 0.265, 0.415), Color("a6694a"), 13, 24, 0.0, null, HONEY)
	for x: float in [-0.32, 0.32]:
		for i in 10:
			var a := i * PI / 10.0
			var b := (i + 1) * PI / 10.0
			k.rod(Vector3(x, 0.025 + 0.250 * sin(a), 0.347 * cos(a)), Vector3(x, 0.025 + 0.250 * sin(b), 0.347 * cos(b)), 0.038, 0.037, 7, GOLD)
	k.blob(Vector3(0, -0.023, 0.414), Vector3(0.15, 0.123, 0.044), GOLD, 7, 13)
	k.blob(Vector3(0, -0.032, 0.450), Vector3(0.048, 0.047, 0.018), DARK, 6, 10)
	k.rod(Vector3(0, -0.070, 0.448), Vector3(0, -0.021, 0.450), 0.014, 0.013, 7, DARK)


static func hole(k: MeshKit, strokes: int) -> void:
	var r := 0.47 + 0.08 * strokes
	var depth := 0.13 + strokes * 0.078
	for i in 26:
		var a := float(i) * TAU / 26.0
		var b := float(i + 1) * TAU / 26.0
		var width := r * (0.92 + 0.07 * cos(a * 5.0) + 0.04 * sin(a * 9.0))
		var wide := r * (0.92 + 0.07 * cos(b * 5.0) + 0.04 * sin(b * 9.0))
		var from := Vector3(cos(a) * width, 0.023, sin(a) * width)
		var to := Vector3(cos(b) * wide, 0.027, sin(b) * wide)
		var low_a := from * 0.43 - Vector3.UP * depth
		var low_b := to * 0.43 - Vector3.UP * depth
		k.quad_out(from, to, low_b, low_a, SAND.darkened(0.20 + 0.11 * sin(i * 1.9)), from * 3.0)
		k.tri_out(low_a, low_b, Vector3.DOWN * (depth + 0.009), Color("746250"), Vector3.DOWN)
		if i % 3 < 2:
			k.blob(from * (1.06 + 0.14 * (i % 3)) + Vector3.UP * 0.018, Vector3(0.11, 0.065 + 0.012 * (i % 4), 0.10), SAND.lightened(0.07 * (i % 3)), 4, 7)


static func driftwood(k: MeshKit) -> void:
	var here := Vector3(-0.32, -0.025, 0.035)
	var mid := Vector3(-0.055, 0.04, -0.055)
	var end := Vector3(0.35, 0.01, 0.015)
	k.rod(here, mid, 0.079, 0.103, 9, HONEY)
	k.rod(mid, end, 0.103, 0.063, 9, WOOD.lightened(0.24))
	k.blob(here, Vector3(0.063, 0.08, 0.076), HONEY, 6, 10)
	k.blob(end, Vector3(0.047, 0.061, 0.057), Color("dec2a0"), 6, 10)
	k.rod(mid, Vector3(0.18, 0.12, -0.18), 0.064, 0.038, 7, WOOD.lightened(0.24))
	for i in 4:
		var x := i * 0.13 - 0.26
		k.rod(Vector3(x, 0.071, 0.086), Vector3(x + 0.11, 0.079, 0.066), 0.011, 0.008, 5, Color("e8c6a3"))


static func purse(k: MeshKit) -> void:
	var c := Color("744e45")
	k.blob(Vector3.ZERO, Vector3(0.148, 0.053, 0.220), c, 6, 12, 0.0, null, Color("a97957"))
	for sx: float in [-1, 1]:
		for sz: float in [-1, 1]:
			var at := Vector3(sx * 0.093, 0, sz * 0.139)
			for i in 8:
				var v := at + Vector3(sx * (0.007 * i + 0.034 * sin(i * 0.47)), 0.012 * sin(i * 0.61), sz * i * 0.024)
				k.rod(at, v, 0.025 - i * 0.0025, 0.023 - i * 0.0025, 6, c.lightened(i * 0.04))
				at = v


static func boot(k: MeshKit) -> void:
	var c := Color("686c4e")
	k.blob(Vector3(0, -0.132, 0.051), Vector3(0.148, 0.065, 0.225), DARK, 8, 12)
	k.blob(Vector3(0, -0.073, 0.12), Vector3(0.129, 0.093, 0.157), c.lightened(0.17), 8, 12)
	k.rod(Vector3(0, -0.10, -0.05), Vector3(0, 0.17, -0.073), 0.132, 0.111, 13, c)
	k.blob(Vector3(0, 0.171, -0.073), Vector3(0.115, 0.05, 0.11), c.lightened(0.18), 6, 12)
	k.blob(Vector3(0, 0.195, -0.073), Vector3(0.086, 0.023, 0.083), DARK, 5, 12)


static func compass(k: MeshKit, at := Vector3.ZERO, size := 1.0) -> void:
	k.rod(at + Vector3(0, 0, -0.046) * size, at + Vector3(0, 0, 0.064) * size, 0.216 * size, 0.221 * size, 16, GOLD)
	k.rod(at + Vector3(0, 0, 0.061) * size, at + Vector3(0, 0, 0.076) * size, 0.175 * size, 0.177 * size, 16, Color("fff0be"))
	k.fin(at + Vector3(-0.065, -0.078, 0.084) * size, at + Vector3(0.085, 0.137, 0.087) * size, at + Vector3(0.017, -0.004, 0.087) * size, Color("b1483e"))
	k.blob(at + Vector3(0.002, 0.007, 0.093) * size, Vector3.ONE * 0.023 * size, WOOD, 6, 10)


static func octopus(k: MeshKit) -> void:
	var c := Color("ca8a87")
	k.blob(Vector3(0, 0.09, 0), Vector3(0.18, 0.183, 0.160), c, 10, 15, 0.0, null, Color("ecc4a4"))
	for side: float in [-1, 1]:
		var at := Vector3(side * 0.076, 0.115, 0.129)
		k.blob(at, Vector3(0.050, 0.057, 0.041), Color("ffe7cc"), 6, 10)
		k.blob(at + Vector3(0.008, 0.004, 0.036), Vector3(0.021, 0.031, 0.014), DARK, 6, 9)
		k.blob(at + Vector3(0.014, 0.016, 0.049), Vector3.ONE * 0.008, Color.WHITE, 5, 8)
	for i in 8:
		var a := i * TAU / 8.0
		var direction := Vector3(cos(a), 0, sin(a))
		var start := direction * 0.078 - Vector3.UP * 0.035
		for j in 6:
			var t := (j + 1.0) / 6.0
			var end := direction * (0.078 + 0.18 * t) + Vector3.UP * (-0.13 * sin(PI * t * 0.84) - 0.035)
			k.rod(start, end, 0.04 - 0.031 * (j / 6.0), 0.04 - 0.032 * t, 6, c.lightened(0.09 * (i % 3)))
			start = end


static func net(k: MeshKit, span: float) -> void:
	var steps := maxi(6, roundi(span / 0.35))
	var rows := 8
	for i in steps:
		var x := span * float(i) / steps
		var end := span * (i + 1.0) / steps
		var color := Color("81aba2") if i % 2 == 0 else Color("72978c")
		for j in rows:
			var top := lerpf(FindGear.NET_HIGH, FindGear.NET_LOW, float(j) / rows)
			var bottom := lerpf(FindGear.NET_HIGH, FindGear.NET_LOW, (j + 1.0) / rows)
			var middle := Vector3((x + end) * 0.5, (top + bottom) * 0.5, 0)
			for d: Vector3 in [Vector3(x, top, 0), Vector3(end, top, 0), Vector3(x, bottom, 0), Vector3(end, bottom, 0)]:
				_net_strand(k, middle, d, color)
		for edge: float in [FindGear.NET_HIGH, FindGear.NET_LOW]:
			k.rod(Vector3(x, edge, 0), Vector3(end, edge, 0), 0.028, 0.028, 6, ROPE, false)
	for x: float in [0, span]:
		k.rod(Vector3(x, 0.05, 0), Vector3(x, FindGear.NET_LOW, 0), 0.028, 0.027, 7, ROPE)
		k.blob(Vector3(x, FindGear.NET_LOW, 0), Vector3(0.078, 0.087, 0.071), Color("728183"), 7, 10)



static func _net_strand(k: MeshKit, a: Vector3, b: Vector3, color: Color) -> void:
	var side := (b - a).cross(Vector3.BACK).normalized() * 0.010
	k.quad_out(a - side, a + side, b + side, b - side, color, a - Vector3.BACK)
