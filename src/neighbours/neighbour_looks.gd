class_name NeighbourLooks

const CREAM := Color("ffe4b5")
const RED := Color("a64c52")
const DARK := Color("67414a")
const WOOD := Color("ab704a")
static var _props := {}


static func build(k: MeshKit, kind: String) -> bool:
	if kind == NeighbourPeople.MAT:
		_mat(k)
	elif kind.begins_with(NeighbourPeople.PORTRAIT):
		_portrait(k, kind.trim_prefix(NeighbourPeople.PORTRAIT))
	elif kind.begins_with(NeighbourPeople.PLAN):
		_keepsake(k, kind.trim_prefix(NeighbourPeople.PLAN))
	else:
		return false
	return true


static func _mat(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.029, 0), Vector3(0.61, 0.034, 0.38), DARK, 5, 24)
	k.blob(Vector3(0, 0.049, 0), Vector3(0.573, 0.024, 0.342), RED, 6, 24)
	for x in range(-8, 9):
		var z := sqrt(1.0 - (x / 9.3) ** 2) * 0.286
		for side: int in [-1, 1]:
			k.blob(Vector3(x * 0.057, 0.065, z * side), Vector3(0.021, 0.009, 0.017), CREAM, 3, 6)
	# The stitched roof and brass door are readable from both sides of the doorstep.
	var roof := Vector3(0, 0.076, -0.17)
	k.rod(roof, Vector3(-0.22, 0.076, 0.015), 0.027, 0.027, 6, CREAM)
	k.rod(roof, Vector3(0.22, 0.076, 0.015), 0.027, 0.027, 6, CREAM)
	k.blob(Vector3(0, 0.073, 0.085), Vector3(0.13, 0.008, 0.11), Color("e8b573"), 5, 14)
	k.blob(Vector3(0.053, 0.083, 0.085), Vector3(0.017, 0.009, 0.017), DARK, 4, 7)


static func _portrait(k: MeshKit, who: String) -> void:
	var look := NeighbourPeople.outfit(who)
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var fur := Wardrobe.color(look.fur)
	var cloth := Wardrobe.color(row.dye)
	var y := 1.28
	k.blob(Vector3(0, y, 0), Vector3(0.405, 0.39, 0.086), DARK, 14, 22)
	k.blob(Vector3(0, y, 0.049), Vector3(0.378, 0.363, 0.053), Color("dba66a"), 14, 24)
	k.blob(Vector3(0, y, 0.088), Vector3(0.333, 0.319, 0.028), cloth.lerp(CREAM, 0.65), 14, 24)
	k.blob(Vector3(0, y - 0.171, 0.116), Vector3(0.196, 0.103, 0.018), cloth, 10, 16)
	for side: int in [-1, 1]:
		var ear := 0.125 if look.animal == "rabbit" else 0.072
		k.blob(Vector3(side * 0.132, y + 0.117, 0.128), Vector3(0.063, ear, 0.023), fur, 8, 12)
		k.blob(Vector3(side * 0.132, y + 0.127, 0.147), Vector3(0.028, ear * 0.61, 0.008), Wardrobe.color(look.inner), 6, 10)
	k.blob(Vector3(0, y - 0.018, 0.131), Vector3(0.193, 0.145, 0.043), fur, 12, 18)
	k.blob(Vector3(0, y - 0.064, 0.166), Vector3(0.117, 0.055, 0.018), Wardrobe.color(look.mark), 10, 14)
	for side: int in [-1, 1]:
		k.blob(Vector3(side * 0.075, y + 0.01, 0.172), Vector3(0.018, 0.023, 0.008), DARK, 6, 9)
	k.blob(Vector3(0, y - 0.039, 0.183), Vector3(0.038, 0.024, 0.012), Wardrobe.color(look.nose), 7, 10)
	k.blob(Vector3(0, y - 0.147, 0.148), Vector3(0.112, 0.031, 0.014), cloth.lightened(0.17), 7, 14)


static func _keepsake(k: MeshKit, who: String) -> void:
	var row: Dictionary = NeighbourPeople.PEOPLE[who]
	var dye := Wardrobe.color(row.dye)
	var edge := dye.lightened(0.25)
	match who:
		"briar":
			k.blob(Vector3(0, 0.21, 0), Vector3(0.31, 0.21, 0.22), WOOD, 9, 17)
			for i in 3:
				var y := 0.12 + i * 0.095
				k.blob(Vector3(0, y, 0.17), Vector3(0.25, 0.046, 0.064), dye.lerp(CREAM, 0.14 * i), 7, 16)
				k.blob(Vector3(0, y, 0.233), Vector3(0.029, 0.022, 0.017), CREAM, 6, 10)
		"fig":
			_plate(k, Color("e6bf89"))
			k.blob(Vector3(0, 0.169, 0), Vector3(0.26, 0.082, 0.205), Color("c67a44"), 8, 18)
			k.blob(Vector3(0, 0.207, 0), Vector3(0.213, 0.052, 0.163), Color("b54e55"), 8, 17)
			for i in 5:
				var x := (i - 2) * 0.067
				var long := 0.155 - absf(x) * 0.46
				k.rod(Vector3(x, 0.246, -long), Vector3(x, 0.246, long), 0.02, 0.019, 8, Color("ecb96f"))
			for i in 4:
				var z := (i - 1.5) * 0.069
				var long := 0.192 - absf(z) * 0.59
				k.rod(Vector3(-long, 0.255, z), Vector3(long, 0.255, z), 0.019, 0.02, 8, Color("f4ce8b"))
		"reed":
			_rack(k, WOOD)
			for i in 4:
				var x := (i - 1.5) * 0.12
				var y := 0.25 + sin(i * 2.4) * 0.065
				k.rod(Vector3(x, 0.50, 0), Vector3(x, y, 0.035), 0.010, 0.010, 5, CREAM)
				k.blob(Vector3(x, y, 0.035), Vector3(0.051, 0.064, 0.049), dye.lerp(Color("ee9e82"), i * 0.30), 7, 11)
		"vesper":
			var head := Vector3(0.00, 0.41, 0.01)
			for foot: Vector3 in [Vector3(-0.22, 0.03, -0.11), Vector3(0.22, 0.03, -0.11), Vector3(0, 0.03, 0.19)]:
				k.rod(foot, head, 0.025, 0.036, 8, WOOD)
				k.blob(foot, Vector3(0.039, 0.032, 0.036), DARK)
			var from := Vector3(-0.22, 0.33, 0.09)
			var to := Vector3(0.23, 0.54, -0.08)
			k.rod(from, to, 0.057, 0.105, 12, dye)
			k.blob(to, Vector3(0.088, 0.092, 0.094), Color("d2a671"), 8, 15)
			k.blob(to + (to - from).normalized() * 0.049, Vector3(0.054, 0.062, 0.065), Color("819fba"), 8, 13)
		"stamp":
			k.blob(Vector3(0, 0.054, 0), Vector3(0.23, 0.053, 0.17), WOOD, 7, 14)
			k.rod(Vector3(0, 0.06, 0), Vector3(0, 0.54, 0), 0.052, 0.033, 9, dye)
			k.rod(Vector3(-0.27, 0.46, 0), Vector3(0.27, 0.51, 0), 0.043, 0.039, 10, WOOD)
			k.blob(Vector3(0.19, 0.51, 0.08), Vector3(0.129, 0.049, 0.091), RED, 7, 12)
			k.blob(Vector3(0.19, 0.543, 0.08), Vector3(0.091, 0.022, 0.066), CREAM, 6, 10)
		"dune":
			var sand := Color("d8ab73")
			_plate(k, sand.darkened(0.13))
			k.blob(Vector3(0, 0.205, 0), Vector3(0.226, 0.147, 0.15), sand, 8, 16)
			for i in 3:
				var at := Vector3((i - 1) * 0.161, 0.14, 0.04 + absf(i - 1) * 0.041)
				var height := 0.29 if i == 1 else 0.19
				k.rod(at, at + Vector3.UP * height, 0.080, 0.062, 10, sand.lightened(0.12 * i))
				k.blob(at + Vector3.UP * height, Vector3(0.068, 0.058, 0.068), sand.lightened(0.18), 8, 11)
			k.rod(Vector3(0, 0.40, 0.04), Vector3(0, 0.60, 0.04), 0.012, 0.012, 7, WOOD)
			k.fin(Vector3(0.01, 0.60, 0.04), Vector3(0.17, 0.555, 0.04), Vector3(0.01, 0.512, 0.04), dye)
		"dew":
			_plate(k, dye)
			k.blob(Vector3(-0.045, 0.236, 0.0), Vector3(0.22, 0.166, 0.18), Color("ab7753"), 8, 16)
			k.blob(Vector3(0.015, 0.143, 0.12), Vector3(0.158, 0.073, 0.069), DARK, 8, 16)
			var snail := Vector3(0.12, 0.145, 0.19)
			k.blob(snail, Vector3(0.114, 0.044, 0.047), Color("9dba74"), 7, 13)
			k.blob(snail + Vector3(-0.018, 0.055, 0.011), Vector3(0.061, 0.073, 0.053), Color("dba582"), 8, 14)
			_arc(k, snail + Vector3(-0.018, 0.055, 0.058), Vector3(0.034, 0, 0), Vector3(0, 0.046, 0), TAU * 1.18, 0.006, CREAM)
			for z: float in [-0.027, 0.027]:
				var feeler := snail + Vector3(0.125, 0.071, z)
				k.rod(snail + Vector3(0.073, 0.015, z * 0.7), feeler, 0.007, 0.005, 6, Color("6c8454"))
				k.blob(feeler, Vector3.ONE * 0.011, DARK)
		"kip":
			_rack(k, dye.darkened(0.22))
			for i in 3:
				var x := (i - 1) * 0.15
				var y := 0.23 + (i % 2) * 0.071
				k.rod(Vector3(x, 0.50, 0), Vector3(x, y + 0.06, 0), 0.009, 0.009, 6, CREAM)
				k.blob(Vector3(x, y, 0), Vector3(0.06, 0.076, 0.055), Color("ccb084").lerp(edge, i * 0.36), 8, 13)
				k.blob(Vector3(x, y - 0.047, 0), Vector3(0.054, 0.015, 0.046), DARK, 6, 13)
		"sol":
			_plate(k, WOOD)
			var tea := Vector3(-0.055, 0.222, 0)
			k.blob(tea, Vector3(0.151, 0.139, 0.138), dye, 10, 18)
			k.blob(tea + Vector3.UP * 0.125, Vector3(0.12, 0.034, 0.111), CREAM, 8, 15)
			k.blob(tea + Vector3.UP * 0.161, Vector3(0.036, 0.036, 0.033), dye, 7, 12)
			k.rod(tea + Vector3(0.105, 0, 0), tea + Vector3(0.215, 0.087, 0.0), 0.045, 0.026, 9, dye)
			_arc(k, tea, Vector3(-0.205, 0, 0), Vector3(0, 0.10, 0), PI, 0.021, edge, -PI * 0.5)
			var cup := Vector3(0.141, 0.14, 0.135)
			k.blob(cup, Vector3(0.073, 0.071, 0.068), CREAM, 8, 14)
			k.blob(cup + Vector3.UP * 0.053, Vector3(0.056, 0.013, 0.052), Color("9a694e"), 7, 14)
		"brisk":
			_plate(k, WOOD)
			k.rod(Vector3(0, 0.06, 0), Vector3(0, 0.54, 0), 0.056, 0.041, 9, WOOD)
			k.blob(Vector3(0.08, 0.34, 0.0), Vector3(0.103, 0.263, 0.097), Color("a3cdd1"), 12, 16)
			k.blob(Vector3(0.08, 0.232, 0.026), Vector3(0.082, 0.127, 0.079), Color("63a5bd"), 10, 15)
			for i in 6:
				var y := 0.18 + i * 0.06
				k.rod(Vector3(0.056, y, 0.098), Vector3(0.095 + (i % 2) * 0.025, y, 0.098), 0.009, 0.009, 6, DARK)
		"mica", "wisp":
			var light := MeshKit.glow(Color("ffb85f") if who == "mica" else Color("c9d3ff"), 0.66)
			_plate(k, dye.darkened(0.26))
			k.blob(Vector3(0, 0.246, 0), Vector3(0.192, 0.19, 0.173), light, 10, 16)
			for i in 6:
				var a := TAU * i / 6
				var out := Vector3(cos(a), 0, sin(a))
				k.rod(out * 0.17 + Vector3.UP * 0.14, out * 0.14 + Vector3.UP * 0.43, 0.021, 0.021, 8, dye)
			k.blob(Vector3(0, 0.452, 0), Vector3(0.199, 0.066, 0.169), dye, 8, 16)
			_arc(k, Vector3(0, 0.49, 0), Vector3(0.064, 0, 0), Vector3(0, 0.071, 0), PI, 0.012, CREAM)
		"tansy":
			for i in 4:
				var at := Vector3(sin(i * 2.2) * 0.033, 0.062 + i * 0.071, 0)
				k.blob(at, Vector3(0.285 - i * 0.018, 0.063, 0.188), dye.lerp(CREAM, i * 0.22), 8, 20)
				for x: int in range(-3, 4):
					k.blob(at + Vector3(x * 0.063, 0.017, 0.168 - i * 0.009), Vector3(0.019, 0.008, 0.005), DARK, 5, 8)
		"brine":
			_plate(k, dye.darkened(0.27))
			k.blob(Vector3(0, 0.124, 0), Vector3(0.255, 0.057, 0.191), Color("84b8b4"), 8, 20)
			for i in 5:
				var a := TAU * i / 5.0
				var off := Vector3(cos(a) * 0.17, 0.161, sin(a) * 0.124)
				k.blob(off, Vector3(0.073, 0.046, 0.056), Color("806c75").lerp(CREAM, 0.16 * (i % 4)), 8, 11)
			for i in 5:
				var a := i * TAU / 5
				k.rod(Vector3(0.012, 0.174, 0.019), Vector3(cos(a), 0, sin(a)) * 0.073 + Vector3.UP * 0.172, 0.022, 0.007, 7, RED)
		"nell":
			_rack(k, WOOD)
			k.blob(Vector3(0, 0.31, 0.066), Vector3(0.28, 0.17, 0.069), Color("d7aa81"), 10, 20)
			for i in 5:
				k.blob(Vector3((i - 2) * 0.09, 0.32, 0.134), Vector3(0.038, 0.074, 0.015), Wardrobe.color((i * 7 + 1) % 25), 7, 12)
		"pike":
			_plate(k, WOOD)
			for side: int in [-1, 1]:
				var at := Vector3(side * 0.137, 0.082, 0)
				k.rod(at, at + Vector3(-side * 0.103, 0.341, 0), 0.051, 0.033, 9, dye)
				k.rod(at, at + Vector3(side * 0.092, 0.359, 0), 0.049, 0.033, 9, dye)
			k.rod(Vector3(-0.28, 0.326, -0.11), Vector3(0.29, 0.42, 0.14), 0.018, 0.009, 7, CREAM)
			k.blob(Vector3(-0.12, 0.332, -0.079), Vector3(0.044, 0.044, 0.036), RED, 7, 12)


static func _plate(k: MeshKit, tint: Color) -> void:
	k.blob(Vector3(0, 0.058, 0), Vector3(0.316, 0.063, 0.244), tint.darkened(0.23), 8, 20)
	k.blob(Vector3(0, 0.083, 0), Vector3(0.294, 0.048, 0.219), tint, 8, 20)


static func _rack(k: MeshKit, tint: Color) -> void:
	_plate(k, tint)
	for x: float in [-0.226, 0.226]:
		k.rod(Vector3(x, 0.08, 0), Vector3(x, 0.49, 0), 0.039, 0.029, 8, tint)
		k.blob(Vector3(x, 0.498, 0), Vector3(0.047, 0.048, 0.045), tint.lightened(0.16), 7, 10)
	k.rod(Vector3(-0.226, 0.49, 0), Vector3(0.226, 0.49, 0), 0.033, 0.033, 8, tint)


static func _arc(k: MeshKit, center: Vector3, x: Vector3, y: Vector3, angle: float, width: float, tint: Color, start := 0.0) -> void:
	var last := center + x * cos(start) + y * sin(start)
	for i in range(1, 13):
		var a := start + angle * i / 12.0
		var next := center + x * cos(a) + y * sin(a)
		k.rod(last, next, width, width, 7, tint)
		last = next


static func knit(k: MeshKit) -> void:
	var wool := Color("b684c3")
	k.blob(Vector3.ZERO, Vector3(0.22, 0.116, 0.08), wool, 10, 20)
	for side: int in [-1, 1]:
		k.blob(Vector3(0.218, side * 0.065, 0), Vector3(0.112, 0.049, 0.036), wool.darkened(0.14), 8, 13)
		k.blob(Vector3(-0.113, 0.018, side * 0.077), Vector3(0.018, 0.021, 0.012), DARK, 6, 10)
	for i in 7:
		var x := (i - 3) * 0.044
		k.blob(Vector3(x, -0.062 + 0.018 * sin(i * 0.74), 0.066), Vector3(0.014, 0.008, 0.008), CREAM, 5, 8)


static func prop(kind: String, dye := 0) -> MeshInstance3D:
	var key := "%s:%d" % [kind, dye]
	if not _props.has(key):
		var k := MeshKit.new()
		match kind:
			"boat": _boat(k)
			"case": _case(k, Wardrobe.color(dye))
			"can":
				k.blob(Vector3(0, -0.07, -0.12), Vector3(0.2, 0.16, 0.14), Color("81a78a"), 8, 14)
				k.rod(Vector3(0.0, -0.12, -0.16), Vector3(0.0, 0.04, -0.42), 0.052, 0.038, 8, Color("689180"))
				k.blob(Vector3(0, 0.035, -0.43), Vector3(0.077, 0.045, 0.054), CREAM)
			"hammer":
				k.rod(Vector3(0, -0.10, -0.05), Vector3(0, 0.30, -0.16), 0.026, 0.024, 8, WOOD)
				k.rod(Vector3(0, 0.30, -0.29), Vector3(0, 0.30, -0.05), 0.062, 0.058, 9, DARK.lightened(0.25))
			"broom":
				k.rod(Vector3(0, -0.6, -0.29), Vector3(0, 0.38, 0.13), 0.027, 0.024, 8, WOOD)
				k.blob(Vector3(0.0, -0.59, -0.29), Vector3(0.13, 0.14, 0.052), CREAM, 7, 10)
			"rod":
				k.rod(Vector3.ZERO, Vector3(0, 0.42, -0.76), 0.043, 0.025, 7, DARK)
				k.rod(Vector3(0, 0.42, -0.76), Vector3(0, 0.62, -1.35), 0.025, 0.011, 7, WOOD)
				k.rod(Vector3(0, 0.62, -1.35), Vector3(0, -0.49, -2.05), 0.009, 0.009, 4, CREAM)
				k.blob(Vector3(0, -0.49, -2.05), Vector3(0.045, 0.075, 0.045), RED)
			"oar":
				k.rod(Vector3.ZERO, Vector3(0, 0, 1.13), 0.043, 0.033, 8, WOOD)
				k.blob(Vector3(0, 0, 1.15), Vector3(0.13, 0.039, 0.25), CREAM, 8, 12)
			"axe", "pick": ToolLooks.build(k, kind)
			"sack": HiredLooks.sack(k)
			"parcel":
				_case(k, CREAM)
		_props[key] = k.commit()
	var mesh := MeshInstance3D.new()
	mesh.mesh = _props[key]
	mesh.material_override = Scenery.material()
	if kind == "boat":
		var rim: Array[Vector3] = []
		for i in 13:
			var a := PI * i / 12.0
			rim.append(Vector3(sin(a) * 0.86, 0.47 + cos(a) ** 2 * 0.19, -cos(a) * 1.49))
		Scenery.keep_dry(mesh, rim)
	return mesh


static func _case(k: MeshKit, dye: Color) -> void:
	var body := dye.lerp(Color("a3604d"), 0.51)
	k.blob(Vector3(0, -0.24, 0), Vector3(0.27, 0.24, 0.113), DARK, 12, 20)
	k.blob(Vector3(0, -0.237, -0.043), Vector3(0.259, 0.223, 0.079), body, 12, 19)
	for x: float in [-0.12, 0.12]:
		k.blob(Vector3(x, -0.21, -0.101), Vector3(0.032, 0.187, 0.028), WOOD, 9, 12)
		k.blob(Vector3(x, -0.108, -0.123), Vector3(0.039, 0.032, 0.008), CREAM, 6, 10)
	k.rod(Vector3(-0.075, -0.05, 0), Vector3(-0.053, 0.025, 0), 0.023, 0.021, 8, DARK)
	k.rod(Vector3(0.075, -0.05, 0), Vector3(0.053, 0.025, 0), 0.023, 0.021, 8, DARK)
	k.rod(Vector3(-0.053, 0.025, 0), Vector3(0.053, 0.025, 0), 0.021, 0.021, 8, DARK)
	k.blob(Vector3(0.104, -0.173, -0.13), Vector3(0.038, 0.071, 0.014), Color("99bd9e"), 6, 10)


static func _boat(k: MeshKit) -> void:
	var hull := Color("a55c49")
	var rail := Color("e2b67a")
	for i in 28:
		var a := TAU * i / 28.0
		var b := TAU * (i + 1) / 28.0
		var one := Vector3(cos(a) * 0.89, 0.47 + absf(sin(a)) * 0.19, sin(a) * 1.55)
		var two := Vector3(cos(b) * 0.89, 0.47 + absf(sin(b)) * 0.19, sin(b) * 1.55)
		var low := Vector3(one.x * 0.66, -0.21, one.z * 0.66)
		var low_next := Vector3(two.x * 0.66, -0.21, two.z * 0.66)
		k.quad_out(one, two, low_next, low, hull.lightened(0.04 * (i % 3)), Vector3.ZERO)
		k.quad_out(one * Vector3(0.94, 1, 0.94), low + Vector3.UP * 0.27, low_next + Vector3.UP * 0.27, two * Vector3(0.94, 1, 0.94), WOOD, one * 1.3)
		k.rod(one, two, 0.073, 0.073, 8, rail)
		k.tri_out(Vector3(0, 0.06, 0), low + Vector3.UP * 0.27, low_next + Vector3.UP * 0.27, DARK, Vector3.DOWN)
	k.blob(Vector3(0, 0.35, 0.02), Vector3(0.82, 0.088, 0.23), rail, 8, 16)
	k.blob(Vector3(0, 0.29, 0.86), Vector3(0.44, 0.095, 0.25), rail, 7, 16)
	for side: int in [-1, 1]:
		k.blob(Vector3(side * 0.86, 0.49, -0.21), Vector3(0.073, 0.093, 0.07), DARK, 7, 10)


static func pick_mat(root: Node3D, id: int, size: Vector3) -> void:
	var pick := Area3D.new()
	pick.collision_layer = Trees.PICK_LAYER
	pick.collision_mask = 0
	pick.monitoring = false
	pick.monitorable = false
	pick.set_meta("piece", id)
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collider.shape = shape
	collider.position.y = size.y * 0.5
	pick.add_child(collider)
	root.add_child(pick)


static func hang_picture(builder: Builder, hit: Dictionary) -> bool:
	var normal: Vector3 = hit.normal
	if absf(normal.y) > 0.22:
		return false
	var collider: Node3D = hit.collider
	var base := builder.player.world.base
	var wall: Base.Piece = base.pieces.get(collider.get_meta("piece", 0))
	if wall == null or Pieces.role(wall.kind) != "wall":
		return false
	var spot: Vector3 = hit.position + normal * 0.13
	spot.x = snappedf(spot.x, 0.05)
	spot.z = snappedf(spot.z, 0.05)
	spot.y = base._surface_under(spot)
	builder._pos = spot
	builder._yaw = atan2(normal.x, normal.z)
	return true
