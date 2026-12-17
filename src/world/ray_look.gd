class_name RayLook
extends RefCounted
## A ray's card fits in a save. Wild cards come from the day and animal number.

const MANTAS := [Color("253d60"), Color("505772"), Color("377267"), Color("775377"),
	Color("824f53"), Color("5375a0"), Color("936d57"), Color("455956")]
const STINGS := [Color("ca9a68"), Color("b88458"), Color("b6a078"), Color("deac82"),
	Color("9d7765"), Color("ceae8a"), Color("a88260"), Color("b79573")]
const MARKS := [Color("fff0d0"), Color("add7ec"), Color("e9c2ac"), Color("c1e5da")]
const SAND_MARKS := [Color("6b4e3a"), Color("3b94ca"), Color("865d46"), Color("ffdead")]

var seed := 0
var span := 3.0
var sting := false
var giant := false
var chord := 1.0
var roundness := 1.0
var sweep := 1.0
var flap := 0.17
var beat := 2.1
var back := Color.WHITE
var mark := Color.WHITE
var pattern := 0


static func wild(id: int, day: int, is_sting: bool) -> RayLook:
	var card := RayLook.new()
	card.seed = mix(id, day)
	card.sting = is_sting
	card.giant = id == 9 and mix(73, day) % 9 == 0
	var rng := RandomNumberGenerator.new()
	rng.seed = card.seed
	var roll := rng.randf()
	if is_sting:
		card.span = rng.randf_range(2.7, 3.5) if roll < 0.065 else rng.randf_range(0.6, 2.0)
	elif card.giant:
		card.span = rng.randf_range(11.0, 14.0)
	else:
		var large := id >= 9 or id % 3 == 2 and roll < 0.39
		card.span = rng.randf_range(5.8, 7.0) if large else rng.randf_range(2.0, 4.0)
	card._dress()
	return card


static func saved(data: Dictionary) -> RayLook:
	var card := RayLook.new()
	card.seed = data.look_seed
	card.span = data.span
	card.sting = data.kind == "stingray"
	card.giant = not card.sting and card.span >= 11.0
	card._dress()
	if int(data.body) != 0:
		card.back = Companion.BODY[data.body].lerp(card.back, 0.42)
	return card


static func mix(id: int, day: int) -> int:
	var n := (day * 1103515245 + id * 1234573 + 9719) & 0x7fffffff
	n = ((n ^ (n >> 16)) * 0x45d9f3b) & 0x7fffffff
	return (n ^ (n >> 16)) & 0x7fffffff


func _dress() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed ^ 0x5cb712e
	chord = rng.randf_range(0.81, 1.17)
	sweep = rng.randf_range(0.68, 1.43)
	roundness = rng.randf_range(3.9, 8.8)
	flap = rng.randf_range(0.12, 0.22) * (0.68 if giant else 1.0)
	beat = rng.randf_range(1.8, 3.0) / pow(span / 3.0, 0.43)
	pattern = rng.randi_range(0, 3)
	if sting:
		back = STINGS[rng.randi() % STINGS.size()]
		mark = SAND_MARKS[pattern]
	else:
		back = MANTAS[rng.randi() % MANTAS.size()]
		mark = MARKS[rng.randi() % MARKS.size()]


static func material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/ray.gdshader")
	return mat


func apply(body: MeshInstance3D) -> void:
	var kit := MeshKit.new()
	_disc(kit)
	_face(kit)
	body.mesh = kit.commit()
	if body.material_override == null or body.material_override is not ShaderMaterial or body.material_override.shader != preload("res://shaders/ray.gdshader"):
		body.material_override = material()
	body.scale = Vector3.ONE * span
	body.custom_aabb = AABB(Vector3(-0.54, -0.29, -0.52), Vector3(1.08, 0.60, 1.72))
	body.set_instance_shader_parameter("fin", Vector4(flap, beat, float(seed % 71), float(sting)))
	body.set_instance_shader_parameter("mark", Vector4(mark.r, mark.g, mark.b, pattern))
	body.set_instance_shader_parameter("paint_seed", float(seed % 997))
	body.set_instance_shader_parameter("scar", float(giant or seed % 5 == 0))


func _disc(kit: MeshKit) -> void:
	var width := 12
	var chords := [0.0, 0.07, 0.17, 0.30, 0.46, 0.63, 0.79, 0.92, 1.0]
	for side: float in [-1.0, 1.0]:
		for i in width:
			var o := float(i) / width
			var n := float(i + 1) / width
			for j in chords.size() - 1:
				var front: float = chords[j]
				var rear: float = chords[j + 1]
				for top: float in [-1.0, 1.0]:
					var a := _point(o, front, side, top)
					var b := _point(n, front, side, top)
					var c := _point(n, rear, side, top)
					var d := _point(o, rear, side, top)
					var paint := back.lerp(Color("fcddba") if sting else Color("dae6e2"), 0.12 * (1.0 - o))
					paint = paint.darkened(o * 0.15 + ((i * 3 + j * 5) % 7) * 0.008)
					paint.a = 0.65
					if top < 0.0:
						var belly := Color("ffe9c8") if sting else Color("e8eee0")
						paint = belly.lerp(back, smoothstep(0.65, 1.0, o) * 0.71 + 0.06)
					var inside := (a + b + c + d) * 0.25 - Vector3.UP * top
					kit.quad_out(a, b, c, d, paint, inside)


func _point(out: float, along: float, side: float, top: float) -> Vector3:
	var middle := lerpf(-0.014, 0.10 * sweep, pow(out, 1.76))
	var half_chord := (0.198 - 0.071 * sin(PI * out * 0.84)) * sqrt(maxf(0.0, 1.0 - pow(out, roundness)))
	var bow := middle - half_chord * (1.0 + 0.11 * sin(PI * out))
	var stern := middle + half_chord
	if sting:
		var rim := sqrt(maxf(0.0, 1.0 - out ** 2.8))
		bow = -0.45 * rim
		stern = 0.43 * rim
	var hump := (0.068 if sting else 0.074) * pow(1.0 - out, 1.55)
	var thick := (hump + 0.014 * sin(PI * out)) * pow(sin(PI * along), 0.73)
	return Vector3(side * out * 0.5, top * thick + (0.004 if sting else 0.05) * out * out,
		lerpf(bow, stern, along) * chord)


func _face(kit: MeshKit) -> void:
	var ink := back.darkened(0.62)
	var lip := back.lightened(0.27)
	var y := 0.040 if sting else 0.027
	var z := -0.226 * chord if sting else -0.195 * chord
	for side: float in [-1.0, 1.0]:
		var at := Vector3(side * (0.084 if sting else 0.098), y, z + 0.018)
		var hood := Vector3(0.024, 0.025, 0.037) if sting else Vector3(0.029, 0.036, 0.039)
		kit.blob(at, hood, back.lerp(lip, 0.58) if sting else lip, 5, 9)
		var eye := at + Vector3(side * 0.018, 0.013, -0.014)
		var scale_eye := 0.76 if giant else 1.0
		kit.blob(eye, Vector3(0.016, 0.021, 0.018) * scale_eye, Color("e0b673"), 5, 8)
		kit.blob(eye + Vector3(side * 0.009, 0.003, -0.006), Vector3(0.012, 0.015, 0.012) * scale_eye, ink, 4, 8)
		kit.blob(eye + Vector3(side * 0.015, 0.011, -0.012), Vector3.ONE * 0.0048 * scale_eye, Color("fff8de"), 3, 6)
		if sting:
			kit.blob(at + Vector3(0, 0.007, 0.058), Vector3(0.015, 0.006, 0.019), ink.lightened(0.22), 3, 7)
		else:
			var root := Vector3(side * 0.074, 0.006, z + 0.027)
			var elbow := root + Vector3(side * 0.038, -0.014, -0.064)
			var tip := elbow + Vector3(side * -0.028, -0.011, -0.040)
			kit.rod(root, elbow, 0.029, 0.024, 9, back)
			kit.blob(elbow, Vector3(0.025, 0.021, 0.028), back, 5, 8)
			kit.rod(elbow, tip, 0.024, 0.016, 8, lip)
			kit.blob(tip, Vector3(0.016, 0.017, 0.020), lip, 4, 8)
		for i in 4:
			var g := Vector3(side * (0.057 + 0.007 * i), -0.058 + 0.004 * i, z * 0.43 + i * 0.033)
			kit.rod(g, g + Vector3(side * 0.038, 0.009, 0.008), 0.004, 0.003, 5, back.lightened(0.23), false)
	if not sting:
		kit.blob(Vector3(0, -0.019, z - 0.002), Vector3(0.073, 0.014, 0.028), ink, 4, 10)
		kit.blob(Vector3(0, -0.027, z - 0.009), Vector3(0.067, 0.009, 0.017), lip, 4, 10)
		kit.blob(Vector3(0, 0.036, 0.177 * chord), Vector3(0.022, 0.037, 0.057), back.darkened(0.21), 4, 8)
	var last := Vector3(0, 0.007, (0.39 if sting else 0.17) * chord)
	for i in 8:
		var t := float(i + 1) / 8.0
		var next := Vector3(sin(t * 4.4) * t * 0.07, 0.009 + sin(t * 4.5) * t * 0.025,
			(0.39 if sting else 0.17) * chord + t * (0.61 if sting else 0.50))
		var r := 0.018 * pow(1.0 - float(i) / 8.0, 1.3) + 0.0015
		var colour := back.darkened(0.28 + 0.10 * (i % 2))
		kit.rod(last, next, r, r * 0.76, 7, colour)
		last = next
