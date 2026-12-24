class_name PowerLooks
## Meshes and sound for the spark pieces.

const OAK := Color("ac6c43")
const HONEY := Color("dfad72")
const BARK := Color("63413a")
const BRASS := Color("e8aa60")
const COPPER := Color("b96950")
const CREAM := Color("f4dfb2")
const MOSS := Color("528a78")
const SEA := Color("78ccc2")
const PINK := Color("d88279")
const GOLD := Color("ffd58b")
const JAR := Color("80efbd")
# Where a station wears its spark bulb, on top of the machine.
const BULBS := {
	"kiln": Vector3(-0.17, 1.44, 0.17), "sawbench": Vector3(-0.85, 0.85, -0.38),
	"solder_bench": Vector3(-0.78, 0.905, 0.20), "winder": Vector3(0.02, 0.545, 0.24),
	"printer": Vector3(0.40, 1.61, -0.10), "cnc": Vector3(0.92, 0.835, 0.0),
	"lathe": Vector3(-0.68, 1.23, -0.05), "sewing": Vector3(-0.56, 0.805, -0.24),
}
const NEW := ["hand_crank", "sunflower_panel", "sail_wheel", "tide_wheel", "spark_jar", "spark_bank", "wire_post", "power_cable", "shell_lamp", "petal_lamp", "string_lights", "garden_pump", "music_box", "power_switch", "dusk_sensor"]

static var _parts: ShaderMaterial
static var _cable: ShaderMaterial
static var _glass: StandardMaterial3D
static var _samples := {}
static var _details := {}
static var _cord: ArrayMesh
static var _tune: AudioStreamWAV
static var _glass_meshes := {}
static var _bulb: ArrayMesh


static func setup() -> void:
	if _parts == null:
		_parts = ShaderMaterial.new()
		_parts.shader = preload("res://shaders/power_parts.gdshader")
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.57, 0.92, 0.82, 0.29)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.17
		_glass.metallic = 0.12


static func sky(time: float, sun: float, part: float) -> void:
	setup()
	var azimuth := deg_to_rad(lerpf(80.0, -80.0, clampf(part / Clock.NIGHT_AT, 0.0, 1.0)) - 45.0)
	RenderingServer.global_shader_parameter_set("spark_sky", Vector4(time, sun, azimuth, 0.0))


static func cable_material() -> ShaderMaterial:
	if _cable == null:
		_cable = ShaderMaterial.new()
		_cable.shader = preload("res://shaders/power_cable.gdshader")
	return _cable


static func cable_mesh() -> ArrayMesh:
	if _cord == null:
		var k := MeshKit.new()
		for i in 12:
			k.rod(Vector3(i / 12.0, 0, 0), Vector3((i + 1.0) / 12.0, 0, 0), 0.022, 0.022, 6, COPPER, false)
		_cord = k.commit()
	return _cord


static func _foot(k: MeshKit, radius: float, color := OAK, at := Vector3.ZERO) -> void:
	k.rod(at, at + Vector3.UP * 0.07, radius * 0.88, radius, 16, BARK)
	k.rod(at + Vector3.UP * 0.07, at + Vector3.UP * 0.19, radius, radius * 0.91, 16, color)
	k.rod(at + Vector3.UP * 0.19, at + Vector3.UP * 0.22, radius * 0.91, radius * 0.76, 16, HONEY)


static func _band(k: MeshKit, at: Vector3, radius: float, across: Vector3, color := BRASS) -> void:
	k.rod(at - across * 0.035, at + across * 0.035, radius, radius, 16, color)


static func _pin(k: MeshKit, y: float, x := 0.0, z := 0.0) -> void:
	var tip := Vector3(x, y, z)
	k.rod(tip - Vector3.UP * 0.15, tip, 0.062, 0.045, 8, COPPER)
	_band(k, tip - Vector3.UP * 0.09, 0.091, Vector3.UP, CREAM)
	k.blob(tip, Vector3.ONE * 0.072, BRASS, 4, 8)


static func _leaf(k: MeshKit, foot: Vector3, tip: Vector3, width: float, color: Color) -> void:
	var side := (tip - foot).cross(Vector3.UP).normalized() * width
	var mid := foot.lerp(tip, 0.48)
	var vein := mid + Vector3.UP * width * 0.34
	k.fin(foot, mid + side, vein, color.lightened(0.12))
	k.fin(vein, mid + side, tip, color)
	k.fin(foot, vein, mid - side, color)
	k.fin(vein, tip, mid - side, color.darkened(0.12))


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"hand_crank":
			_foot(k, 0.56)
			k.rod(Vector3(0, 0.16, 0), Vector3(0, 0.78, 0), 0.31, 0.22, 9, MOSS)
			k.blob(Vector3(0, 0.74, 0), Vector3(0.27, 0.27, 0.25), MOSS)
			for x: float in [-0.29, 0.29]:
				k.rod(Vector3(x, 0.14, 0), Vector3(x * 0.60, 0.79, 0), 0.068, 0.075, 8, OAK)
			k.rod(Vector3(0, 0.74, -0.4), Vector3(0, 0.74, 0.4), 0.075, 0.075, 9, BRASS)
			_pin(k, 1.02)
			for x: float in [-0.13, 0.0, 0.13]:
				k.blob(Vector3(x, 0.52, 0.22), Vector3(0.035, 0.044, 0.025), HONEY, 4, 6)
		"sunflower_panel":
			_foot(k, 0.50, MOSS)
			k.rod(Vector3(0, 0.18, 0), Vector3(-0.07, 0.8, 0.02), 0.095, 0.08, 8, MOSS)
			k.rod(Vector3(-0.07, 0.8, 0.02), Vector3(0, 1.38, 0), 0.08, 0.045, 8, MOSS.lightened(0.15))
			_leaf(k, Vector3(-0.05, 0.65, 0), Vector3(0.62, 0.9, 0.21), 0.15, MOSS)
			_leaf(k, Vector3(-0.02, 0.89, 0), Vector3(-0.63, 1.14, 0.16), 0.15, MOSS)
			_leaf(k, Vector3(-0.04, 0.59, 0), Vector3(-0.16, 0.8, -0.54), 0.13, MOSS.darkened(0.08))
			k.blob(Vector3(0, 1.32, 0), Vector3(0.17, 0.135, 0.17), Color("48756a"), 4, 9)
			_pin(k, 0.38)
		"sail_wheel":
			_foot(k, 0.58)
			for x: float in [-0.38, 0.38]:
				k.rod(Vector3(x, 0.13, 0.12), Vector3(x * 0.25, 2.35, 0.02), 0.115, 0.055, 7, OAK)
				k.rod(Vector3(x, 0.25, 0.19), Vector3(-x * 0.6, 1.51, 0.05), 0.055, 0.045, 6, HONEY)
			for y: float in [0.52, 1.18, 1.8]:
				k.rod(Vector3(-0.43 + y * 0.10, y, 0.05), Vector3(0.43 - y * 0.10, y, 0.05), 0.072, 0.072, 7, HONEY)
			k.rod(Vector3(0, 0.22, -0.42), Vector3(0, 2.2, 0.06), 0.12, 0.07, 7, BARK)
			k.blob(Vector3(0, 2.36, 0.02), Vector3(0.2, 0.19, 0.25), HONEY)
			k.rod(Vector3(0, 2.35, 0.10), Vector3(0, 2.35, 0.59), 0.08, 0.065, 8, BRASS)
			_pin(k, 0.44)
		"tide_wheel":
			for x: float in [-0.55, 0.55]:
				k.rod(Vector3(x, 0.17, -0.46), Vector3(x, 0.17, 0.46), 0.16, 0.16, 8, OAK)
				k.rod(Vector3(x, 0.17, -0.24), Vector3(x * 0.76, 0.93, -0.03), 0.11, 0.085, 8, MOSS)
				k.rod(Vector3(x, 0.17, 0.33), Vector3(x * 0.76, 0.93, -0.03), 0.11, 0.085, 8, COPPER)
			k.rod(Vector3(0, 0.15, 0.01), Vector3(0, 1.66, -0.18), 0.14, 0.093, 9, MOSS)
			k.blob(Vector3(0, 1.64, -0.18), Vector3(0.24, 0.15, 0.22), COPPER)
			k.rod(Vector3(0, 0.98, -0.11), Vector3(0, 0.98, 0.48), 0.097, 0.09, 8, BRASS)
			_pin(k, 1.8)
		"spark_jar", "spark_bank":
			_jar(k, kind == "spark_bank")
		"wire_post":
			_foot(k, 0.34)
			k.rod(Vector3.ZERO, Vector3.UP * 1.85, 0.12, 0.088, 8, OAK)
			for y: float in [0.30, 0.36, 1.52, 1.59]:
				_band(k, Vector3.UP * y, 0.128 if y < 1.0 else 0.103, Vector3.UP, SEA)
			k.rod(Vector3(-0.25, 1.66, 0), Vector3(0.25, 1.66, 0), 0.056, 0.056, 7, HONEY)
			for x: float in [-0.22, 0.22]:
				_pin(k, 1.76, x)
			_pin(k, 1.95)
		"power_cable":
			var at := Vector3(0.29, 0.1, 0)
			_band(k, at - Vector3.UP * 0.059, 0.33, Vector3.UP, OAK)
			_band(k, at + Vector3.UP * 0.191, 0.32, Vector3.UP, HONEY)
			k.rod(at - Vector3.UP * 0.02, at + Vector3.UP * 0.17, 0.235, 0.235, 10, BARK)
			for i in 57:
				var a := i * TAU / 27.0
				var b := (i + 1.0) * TAU / 27.0
				var start := at + Vector3(cos(a) * 0.258, i * 0.00255, sin(a) * 0.258)
				var end := at + Vector3(cos(b) * 0.258, (i + 1) * 0.00255, sin(b) * 0.258)
				k.rod(start, end, 0.031, 0.031, 6, COPPER)
			k.rod(Vector3(0.49, 0.244, 0.166), Vector3(0.60, 0.32, 0.23), 0.032, 0.028, 7, COPPER)
			k.blob(Vector3(0.60, 0.32, 0.23), Vector3.ONE * 0.05, BRASS, 4, 8)
			k.blob(at + Vector3.UP * 0.226, Vector3(0.075, 0.017, 0.075), BARK, 4, 8)
		"shell_lamp":
			_foot(k, 0.32, PINK)
			k.blob(Vector3(0, 0.31, 0), Vector3(0.28, 0.12, 0.24), COPPER)
			for i in 9:
				var a := lerpf(-1.34, 1.34, i / 8.0)
				var rim := Vector3(sin(a) * 0.43, 0.33 + cos(a) * 0.39, -0.16 - cos(a) * 0.09)
				k.rod(Vector3(0, 0.3, -0.05), rim, 0.07, 0.075, 7, CREAM if i % 2 else PINK.lightened(0.26))
				k.blob(rim, Vector3.ONE * 0.071, CREAM, 3, 6)
		"petal_lamp":
			_foot(k, 0.41, MOSS)
			k.rod(Vector3(0, 0.19, 0), Vector3(-0.14, 1.47, 0.02), 0.073, 0.046, 8, COPPER)
			k.rod(Vector3(-0.14, 1.47, 0.02), Vector3(0.10, 1.78, 0.08), 0.046, 0.058, 8, COPPER)
			_leaf(k, Vector3(-0.08, 0.87, 0.02), Vector3(0.36, 1.06, 0.21), 0.13, MOSS)
			for i in 6:
				var a := i * TAU / 6.0
				var dir := Vector3(cos(a), 0, sin(a))
				var top := Vector3(0.10, 1.77, 0.08)
				k.rod(top + dir * 0.09, top + dir * 0.34 - Vector3.UP * 0.23, 0.082, 0.132, 7, PINK.lightened(0.18 * (i % 2)))
		"string_lights":
			for x: float in [-1.42, 1.42]:
				_foot(k, 0.17, MOSS, Vector3(x, 0, 0))
				k.rod(Vector3(x, 0.14, 0), Vector3(x, 2.28, 0), 0.076, 0.052, 8, OAK)
				k.blob(Vector3(x, 2.3, 0), Vector3.ONE * 0.095, BRASS, 4, 8)
			for i in 12:
				k.rod(_strand(i / 12.0), _strand((i + 1.0) / 12.0), 0.021, 0.021, 6, BARK, false)
			for i in 7:
				var tip := _strand((i + 1) / 8.0)
				k.rod(tip, tip - Vector3.UP * 0.12, 0.035, 0.048, 7, COPPER)
		"garden_pump":
			_foot(k, 0.51, MOSS)
			k.blob(Vector3(0, 0.42, 0), Vector3(0.35, 0.24, 0.31), COPPER, 6, 10)
			k.rod(Vector3(0, 0.51, 0), Vector3(0, 0.90, 0), 0.105, 0.077, 10, MOSS)
			k.rod(Vector3(0, 0.88, 0), Vector3(0, 0.93, 0.24), 0.087, 0.089, 9, BRASS)
			k.rod(Vector3(0, 0.93, 0.23), Vector3(0, 0.90, 0.37), 0.09, 0.082, 9, BRASS)
			k.rod(Vector3(0, 0.91, 0.34), Vector3(0, 0.80, 0.47), 0.084, 0.070, 9, COPPER)
			k.rod(Vector3(0, 0.80, 0.47), Vector3(0, 0.785, 0.487), 0.050, 0.047, 9, BARK)
			k.blob(Vector3(0, 0.46, 0.30), Vector3(0.17, 0.16, 0.08), MOSS)
		"music_box":
			_foot(k, 0.42, PINK)
			k.rod(Vector3(0, 0.19, 0), Vector3(0, 0.33, 0), 0.375, 0.36, 16, OAK)
			_band(k, Vector3.UP * 0.3, 0.385, Vector3.UP, BRASS)
			k.blob(Vector3(0, 0.23, 0.365), Vector3(0.10, 0.045, 0.025), MOSS, 4, 8)
			k.rod(Vector3(0.25, 0.30, -0.1), Vector3(0.25, 0.53, -0.1), 0.053, 0.047, 8, BRASS)
			k.rod(Vector3(0.25, 0.53, -0.1), Vector3(0.12, 0.67, -0.1), 0.045, 0.10, 8, COPPER)
			k.rod(Vector3(0.12, 0.67, -0.1), Vector3(-0.06, 0.78, -0.1), 0.10, 0.19, 9, BRASS)
			k.rod(Vector3(-0.06, 0.78, -0.1), Vector3(-0.11, 0.81, -0.1), 0.19, 0.18, 9, PINK)
			k.rod(Vector3(-0.09, 0.80, -0.1), Vector3(-0.115, 0.818, -0.1), 0.143, 0.139, 9, BARK)
		"power_switch":
			_foot(k, 0.34, PINK)
			k.rod(Vector3(0, 0.16, 0), Vector3(0, 0.66, 0), 0.18, 0.14, 9, OAK)
			k.blob(Vector3(0, 0.64, 0.06), Vector3(0.25, 0.18, 0.21), MOSS)
			k.blob(Vector3(0, 0.64, 0.24), Vector3(0.13, 0.13, 0.063), BRASS, 5, 9)
			_pin(k, 0.86)
		"dusk_sensor":
			_foot(k, 0.34, MOSS)
			k.rod(Vector3(0, 0.18, 0), Vector3(0, 0.62, 0), 0.13, 0.09, 8, OAK)
			k.blob(Vector3(0, 0.63, 0.08), Vector3(0.29, 0.26, 0.17), COPPER, 6, 12)
			k.blob(Vector3(-0.035, 0.65, 0.19), Vector3(0.24, 0.21, 0.08), MOSS, 6, 10)
			_pin(k, 0.55)
		_:
			return false
	return true


static func _jar(k: MeshKit, big: bool) -> void:
	var r := 0.53 if big else 0.31
	var h := 0.97 if big else 0.75
	_foot(k, r + 0.09, MOSS if big else OAK)
	for y: float in [0.25, h]:
		_band(k, Vector3.UP * y, r + 0.034, Vector3.UP, COPPER)
		_band(k, Vector3.UP * (y + 0.034), r + 0.045, Vector3.UP, BRASS)
	for i in (6 if big else 4):
		var a := (i + 0.5) * TAU / (6.0 if big else 4.0)
		var at := Vector3(cos(a), 0, sin(a)) * r
		k.rod(at + Vector3.UP * 0.22, at + Vector3.UP * (h + 0.03), 0.036, 0.032, 6, OAK)
		k.blob(at + Vector3.UP * (h + 0.06), Vector3.ONE * 0.041, CREAM, 3, 6)
	k.rod(Vector3.UP * (h + 0.04), Vector3.UP * (h + 0.12), r * 0.68, r * 0.49, 10, HONEY)
	_pin(k, 1.1 if big else 0.88)


static func _strand(t: float) -> Vector3:
	return Vector3(lerpf(-1.42, 1.42, t), 2.29 - sin(PI * t) * 0.37, 0)


static func _offset(kind: String) -> Vector3:
	match kind:
		"hand_crank": return Vector3(0, 0.74, 0)
		"sunflower_panel": return Vector3(0, 1.38, 0)
		"sail_wheel": return Vector3(0, 2.35, 0.49)
		"tide_wheel": return Vector3(0, 0.98, 0.42)
		"spark_jar", "spark_bank": return Vector3(0, 0.27, 0)
		"shell_lamp": return Vector3(0, 0.44, 0.08)
		"petal_lamp": return Vector3(0.10, 1.49, 0.08)
		"garden_pump": return Vector3(0, 0.45, 0.39)
		"music_box": return Vector3(0, 0.40, 0.055)
		"power_switch": return Vector3(0, 0.64, 0.30)
		"dusk_sensor": return Vector3(-0.035, 0.65, 0.27)
	return Vector3.ZERO


static func _detail(k: MeshKit, kind: String, o: Vector3) -> void:
	match kind:
		"hand_crank":
			for s: float in [-1.0, 1.0]:
				var at := o + Vector3(0, 0, s * 0.35)
				k.rod(at - Vector3.BACK * 0.045, at + Vector3.BACK * 0.045, 0.20, 0.20, 12, HONEY)
				k.rod(at, at + Vector3(s * 0.31, 0.18, 0), 0.055, 0.047, 7, BRASS)
				k.rod(at + Vector3(s * 0.31, 0.18, 0), at + Vector3(s * 0.31, 0.18, s * 0.19), 0.076, 0.069, 8, PINK)
				for i in 6:
					var a := i * TAU / 6.0
					k.blob(at + Vector3(cos(a) * 0.16, sin(a) * 0.16, s * 0.049), Vector3.ONE * 0.025, COPPER, 3, 6)
		"sunflower_panel":
			k.rod(o - Vector3.UP * 0.05, o + Vector3.UP * 0.045, 0.23, 0.24, 12, COPPER)
			k.blob(o + Vector3.UP * 0.065, Vector3(0.17, 0.074, 0.17), GOLD, 5, 9)
			for i in 8:
				var a := i * TAU / 8.0
				var way := Vector3(cos(a), 0, sin(a))
				var side := way.cross(Vector3.UP)
				var mid := o + way * 0.52
				var base := o + way * 0.17
				var top := o + way * 0.88 + Vector3.UP * 0.14
				var rib := mid + Vector3.UP * 0.17
				var edge: Array[Vector3] = [
					base, mid + side * 0.151 + Vector3.UP * 0.05,
					top - way * 0.10 + side * 0.13, top + side * 0.043,
					top - side * 0.043, top - way * 0.10 - side * 0.13,
					mid - side * 0.151 + Vector3.UP * 0.05,
				]
				for j in edge.size():
					var tone: Color = [SEA.lightened(0.24), SEA, Color("557da8"), Color("4ca3a6")][mini(3, j / 2)]
					var next := edge[(j + 1) % edge.size()]
					k.fin(edge[j], next, rib, MeshKit.glow(tone, 0.24))
					k.rod(edge[j], next, 0.014, 0.014, 5, BRASS)
				k.rod(base, rib, 0.009, 0.009, 5, Color("aee8d5"))
				k.rod(rib, top, 0.009, 0.009, 5, Color("aee8d5"))
		"sail_wheel":
			for i in 5:
				var a := i * TAU / 5.0
				var d := Vector3(cos(a), sin(a), 0)
				var side := Vector3(-d.y, d.x, 0)
				var inboard := o + d * 0.28
				var tip := o + d * 1.18
				var corner := tip + side * 0.35
				var curved := o + d * 0.73 + side * 0.18 + Vector3.BACK * 0.17
				var cloth: Color = [CREAM, PINK, SEA, CREAM, Color("e1a868")][i]
				k.rod(o, tip, 0.034, 0.025, 7, HONEY)
				k.rod(tip, corner, 0.023, 0.017, 6, OAK)
				k.fin(inboard, tip, curved, cloth)
				k.fin(tip, corner, curved, cloth.lightened(0.13))
				k.fin(corner, inboard + side * 0.10, curved, cloth.darkened(0.09))
				k.rod(inboard + side * 0.10, corner, 0.009, 0.009, 5, CREAM)
				k.blob(tip, Vector3.ONE * 0.034, BRASS, 4, 6)
			k.blob(o, Vector3(0.15, 0.15, 0.13), BRASS, 5, 10)
		"tide_wheel":
			for i in 8:
				var a := i * TAU / 8.0
				var d := Vector3(cos(a), sin(a), 0)
				var wing := Vector3(-d.y, d.x, 0)
				var tip := o + d * 0.70
				k.rod(o + d * 0.10, tip, 0.047, 0.05, 7, HONEY)
				var curl := Basis(Vector3.BACK, a + 0.55)
				var paddle := tip - d * 0.043 + wing * 0.05
				for j in 3:
					var s := (j - 1) * 0.12
					var ridge := paddle + curl * Vector3(s, s * s * 2.1, 0)
					k.box(ridge, Vector3(0.119, 0.065, 0.38), MOSS.lightened(0.08 * (j + i % 2)), curl)
				for z: float in [-0.196, 0.196]:
					k.rod(paddle + curl * Vector3(-0.14, 0.034, z), paddle + curl * Vector3(0.15, 0.039, z), 0.023, 0.023, 6, COPPER)
					k.blob(paddle + Vector3(0, 0, z), Vector3.ONE * 0.033, BRASS, 4, 7)
			k.blob(o + Vector3.BACK * 0.06, Vector3(0.19, 0.19, 0.11), BRASS, 5, 10)
		"spark_jar", "spark_bank":
			var big := kind == "spark_bank"
			var r := 0.45 if big else 0.255
			var h := 0.69 if big else 0.47
			var glow := MeshKit.glow(JAR, 0.73)
			k.rod(o, o + Vector3.UP * (h * 0.93), r, r * 0.96, 12, glow)
			k.blob(o + Vector3.UP * (h * 0.93), Vector3(r * 0.96, h * 0.075, r * 0.96), MeshKit.glow(SEA.lightened(0.35), 0.65), 4, 12)
			for i in 5:
				var a := i * 2.4
				var at := o + Vector3(cos(a) * r * 0.85, h * (0.18 + i * 0.16), sin(a) * r * 0.85)
				k.blob(at, Vector3.ONE * r * 0.16, MeshKit.glow(Color("d4ffd7"), 0.9), 4, 7)
		"shell_lamp":
			k.blob(o, Vector3(0.20, 0.17, 0.17), MeshKit.glow(GOLD, 0.96), 6, 10)
		"petal_lamp":
			k.blob(o, Vector3(0.23, 0.17, 0.23), MeshKit.glow(Color("ffdf9b"), 0.94), 5, 10)
			k.blob(o - Vector3.UP * 0.22, Vector3(0.036, 0.07, 0.036), MeshKit.glow(GOLD, 0.66), 4, 8)
		"string_lights":
			for i in 7:
				var at := _strand((i + 1) / 8.0) + o - Vector3.UP * 0.16
				var color: Color = [Color("ffc38d"), Color("ffae9a"), Color("c4edc4"), Color("ffe09b")][i % 4]
				k.blob(at, Vector3(0.071, 0.087, 0.071), MeshKit.glow(color, 0.9), 5, 8)
		"garden_pump":
			for i in 3:
				var a := i * TAU / 3.0
				var d := Vector3(cos(a), sin(a), 0)
				k.rod(o, o + d * 0.11, 0.031, 0.041, 6, BRASS)
			k.blob(o + Vector3.BACK * 0.016, Vector3(0.048, 0.048, 0.041), GOLD, 4, 9)
		"music_box":
			k.rod(o - Vector3.UP * 0.06, o - Vector3.UP * 0.025, 0.27, 0.27, 12, MOSS.darkened(0.36))
			k.rod(o - Vector3.UP * 0.025, o + Vector3.UP * 0.005, 0.13, 0.13, 10, PINK)
			k.blob(o + Vector3.UP * 0.016, Vector3(0.045, 0.026, 0.045), BRASS, 4, 8)
			k.rod(o + Vector3(0.16, -0.015, 0), o + Vector3(0.24, -0.015, 0), 0.023, 0.021, 5, CREAM)
		"power_switch":
			var tip := o + Vector3(0, 0.19, 0.12)
			k.rod(o, tip, 0.035, 0.040, 8, COPPER)
			k.blob(tip, Vector3(0.071, 0.064, 0.057), PINK.lightened(0.29), 5, 9)
		"dusk_sensor":
			for i in 7:
				var a := lerpf(-1.22, 1.55, i / 6.0)
				var b := lerpf(-1.22, 1.55, (i + 1) / 6.0)
				var from := o + Vector3(-cos(a) * 0.132, sin(a) * 0.155, 0)
				var to := o + Vector3(-cos(b) * 0.132, sin(b) * 0.155, 0)
				k.rod(from, to, 0.038, 0.038, 7, MeshKit.glow(CREAM, 0.78))
			k.blob(o + Vector3(0.10, 0.02, 0), Vector3.ONE * 0.035, MeshKit.glow(GOLD, 0.82), 4, 7)


static func sample(kind: String) -> ArrayMesh:
	if not _samples.has(kind):
		var k := MeshKit.new()
		build(k, kind)
		_detail(k, kind, _offset(kind))
		if kind in Pieces.PLUMP:
			k.soften()
		_samples[kind] = k.commit()
	return _samples[kind]


## The wind turbine in its other look: five cloth sails that turn as fast as it makes sparks.
static func sails(base: Base, p: Base.Piece, root: Node3D) -> void:
	setup()
	if not _details.has("sail_wheel"):
		var k := MeshKit.new()
		_detail(k, "sail_wheel", Vector3.ZERO)
		_details["sail_wheel"] = k.commit()
	var wheel := base._mesh(root, _details["sail_wheel"], _parts)
	wheel.position = _offset("sail_wheel")
	wheel.extra_cull_margin = 1.6
	p.parts["spark_detail"] = wheel
	if not _details.has("turbine_sails"):          # something to hold its cable
		var k := MeshKit.new()
		var port: float = Power.KINDS.turbine.port
		k.rod(Vector3(0, 0.5, 0.04), Vector3(0, port, 0), 0.05, 0.045, 7, OAK)
		_pin(k, port)
		_details["turbine_sails"] = k.commit()
	base._mesh(root, _details["turbine_sails"])


static func furnish(base: Base, p: Base.Piece, root: Node3D) -> void:
	var kind := p.kind
	if kind == "turbine" and p.data.get("sails", false):
		return
	if kind in ["tank", "aquarium"]:
		if kind == "tank":
			p.parts["spark_light"] = base._glow(root, Vector3(0, 1.17, 0), SEA, 2.8, 0.0)
		return
	if kind == "turbine":
		setup()
		# The wind turns its blades by itself.
		if not _details.has(kind):
			var k := MeshKit.new()
			_pin(k, Power.KINDS[kind].port)
			_details[kind] = k.commit()
		base._mesh(root, _details[kind])
		return
	if BULBS.has(kind):
		setup()
		var bulb := base._mesh(root, _bulb_mesh(), _parts)
		bulb.position = BULBS[kind]
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bulb.visible = false
		bulb.set_instance_shader_parameter("spark_motion", Vector4(0, 0, 0, 6))
		p.parts["spark_bulb"] = bulb
		return
	if not kind in NEW or kind in ["wire_post", "power_cable"]:
		return
	setup()
	if not _details.has(kind):
		var k := MeshKit.new()
		_detail(k, kind, Vector3.ZERO)
		if kind in Pieces.PLUMP:
			k.soften()
		_details[kind] = k.commit()
	var detail := base._mesh(root, _details[kind], _parts)
	detail.position = _offset(kind)
	detail.extra_cull_margin = 1.6
	p.parts["spark_detail"] = detail
	match kind:
		"sunflower_panel":
			detail.set_instance_shader_parameter("spark_motion", Vector4(0, 0, 0, 2))
			detail.set_instance_shader_parameter("spark_look", Vector4(0.65, p.yaw, 0, 0))
		"spark_jar", "spark_bank":
			if not _glass_meshes.has(kind):
				var k := MeshKit.new()
				var r := 0.54 if kind == "spark_bank" else 0.32
				var h := 0.97 if kind == "spark_bank" else 0.75
				k.rod(Vector3.UP * 0.25, Vector3.UP * h, r, r, 12, Color.WHITE, false)
				_glass_meshes[kind] = k.commit()
			var glass := base._mesh(root, _glass_meshes[kind], _glass)
			glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			detail.set_instance_shader_parameter("spark_motion", Vector4(0, 0, 0, 3))
		"string_lights", "shell_lamp", "petal_lamp":
			var reach := 7.0 if kind != "shell_lamp" else 4.5
			var at := Vector3(0, 1.92, 0) if kind == "string_lights" else detail.position
			p.parts["spark_light"] = base._glow(root, at, Color("ffd794"), reach, 0.0)


## A station on a grid wears a little bulb. It glows while sparks run the machine.
static func bulb(p: Base.Piece, on_grid: bool, row: Vector4i) -> void:
	var glass: MeshInstance3D = p.parts.get("spark_bulb")
	if glass == null:
		return
	glass.visible = on_grid
	glass.set_instance_shader_parameter("spark_look", Vector4(row.y * 0.01, 0, 0, 0))


static func _bulb_mesh() -> ArrayMesh:
	if _bulb == null:
		var k := MeshKit.new()
		k.rod(Vector3.ZERO, Vector3.UP * 0.04, 0.088, 0.082, 12, OAK)
		k.rod(Vector3.UP * 0.04, Vector3.UP * 0.09, 0.062, 0.055, 12, COPPER)
		_band(k, Vector3.UP * 0.074, 0.066, Vector3.UP, BRASS)
		k.blob(Vector3.UP * 0.185, Vector3(0.095, 0.11, 0.095), MeshKit.glow(GOLD, 0.92), 7, 12)
		k.blob(Vector3.UP * 0.30, Vector3.ONE * 0.02, BRASS, 3, 6)
		k.soften()
		_bulb = k.commit()
	return _bulb


static func reading(p: Base.Piece, row: Vector4i, time: float) -> void:
	if ReefHome.is_room(p.kind):
		return                      # ReefLife looks after its lamps
	if SeaPower.PIECES.has(p.kind):
		SeaLooks.reading(p, row, time)
		return
	var draw := row.y * 0.01
	if p.parts.has("spark_light"):
		var light: OmniLight3D = p.parts.spark_light
		light.light_energy = draw * (1.35 if p.kind != "shell_lamp" else 0.82)
		light.visible = draw > 0.005
	if p.kind == "aquarium" and p.parts.has("water"):
		p.parts.water.light_energy = 0.7 + 1.2 * draw
	var detail: MeshInstance3D = p.parts.get("spark_detail")
	if detail == null:
		return
	match p.kind:
		"sunflower_panel":
			return
		"spark_jar", "spark_bank":
			detail.set_instance_shader_parameter("spark_look", Vector4(row.z * 0.01, 0, 0, 0))
			detail.visible = row.z > 0
		"shell_lamp", "petal_lamp", "string_lights":
			detail.set_instance_shader_parameter("spark_look", Vector4(draw, 0, 0, 0))
		"dusk_sensor":
			detail.set_instance_shader_parameter("spark_motion", Vector4(0, 0, 0, 5))
			detail.set_instance_shader_parameter("spark_look", Vector4(float(p.data.get("power_on", true)), 0, 0, 0))
		"power_switch":
			detail.rotation.z = -0.62 if p.data.get("power_on", true) else 2.5
		_:
			var rate := draw * 3.0
			match p.kind:
				"hand_crank": rate = row.x * 0.051
				"sail_wheel", "turbine": rate = row.x * 0.035
				"tide_wheel": rate = row.x * 0.012
				"music_box": rate = draw * 0.72
			var before: Vector4 = p.parts.get("spark_motion", Vector4.ZERO)
			if not is_equal_approx(before.y, rate):
				var angle := fposmod(before.x + before.y * (time - before.z), TAU)
				var motion := Vector4(angle, rate, time, 4.0 if p.kind == "music_box" else 1.0)
				p.parts["spark_motion"] = motion
				detail.set_instance_shader_parameter("spark_motion", motion)


static func ratchet(p: Base.Piece) -> void:
	if p.node == null:
		return
	var cam := p.node.get_viewport().get_camera_3d()
	if cam != null and cam.global_position.distance_squared_to(p.pos) < 196.0:
		Sfx.play_at("reel", p.pos + Vector3.UP * 0.7, -12.0, 0.72)
		Sfx.play_at("clink", p.pos + Vector3.UP * 0.7, -24.0, 1.35)


static func music(p: Base.Piece, draw: float, camera: Camera3D) -> void:
	if p.node == null:
		return
	var player: AudioStreamPlayer3D = p.parts.get("spark_music")
	var play := draw > 0.08 and camera != null and camera.global_position.distance_squared_to(p.pos) < 324.0
	if not play:
		if player != null:
			player.stop()
		return
	if player == null:
		player = AudioStreamPlayer3D.new()
		player.position.y = 0.65
		player.bus = "Music"
		player.stream = _music()
		player.max_distance = 18.0
		player.unit_size = 2.5
		p.node.add_child(player)
		p.parts["spark_music"] = player
	player.volume_db = lerpf(-26.0, -11.0, draw)
	player.pitch_scale = lerpf(0.77, 1.0, draw)
	if not player.playing:
		player.play()


static func _music() -> AudioStreamWAV:
	if _tune != null:
		return _tune
	var notes := [72, 76, 79, 76, 74, 77, 81, 0, 79, 72, 76, 74, 69, 71, 72, 0]
	var rate := 12000
	var step := 5400
	var frames := notes.size() * step
	var wave := PackedFloat32Array()
	wave.resize(frames)
	for i in notes.size():
		if notes[i] == 0:
			continue
		var pitch := TAU * 440.0 * pow(2.0, (notes[i] - 69) / 12.0)
		for j in step * 2:
			var t := float(j) / rate
			var env := smoothstep(0.0, 0.008, t) * exp(-t * 8.5)
			var ring := sin(t * pitch) + 0.26 * sin(t * pitch * 2.01) + 0.1 * sin(t * pitch * 4.03)
			wave[(i * step + j) % frames] += env * ring * 0.45
	var bytes := PackedByteArray()
	bytes.resize(frames * 2)
	for i in frames:
		bytes.encode_s16(i * 2, roundi(wave[i] * 25000.0))
	_tune = AudioStreamWAV.new()
	_tune.format = AudioStreamWAV.FORMAT_16_BITS
	_tune.mix_rate = rate
	_tune.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_tune.loop_end = frames
	_tune.data = bytes
	return _tune
