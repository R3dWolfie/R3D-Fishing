class_name StoneLooks
## A flat pebble, somebody very round from the sea, and the stone on the beach with a number on it.

const NOSE := Vector3(0, 0.50, -0.44)

const MIDDLE := Vector3(0, 0.36, 0)       # of the stone on the beach
const WIDE := Vector3(0.70, 0.58, 0.50)

static var _kept := {}
static var _fish := {}


static func pebble() -> ArrayMesh:
	if not _kept.has("pebble"):
		var s := Soft.new()
		s.ball(Vector3.ZERO, Vector3(0.078, 0.022, 0.064), Color("9aa2ac"), Basis.IDENTITY, 8)
		s.ball(Vector3(0.014, 0.0, 0), Vector3(0.013, 0.0228, 0.0638), Color("dfe2e4"), Basis(Vector3.UP, 0.25), 8)        # a pale vein through it
		s.ball(Vector3(-0.030, 0.0, 0), Vector3(0.006, 0.0212, 0.0590), Color("c3c9ce"), Basis(Vector3.UP, 0.18), 8)
		_kept["pebble"] = s.commit()
	return _kept["pebble"]


static func fish_skin(key: int) -> ShaderMaterial:
	var which := absi(key) % 3
	if not _fish.has(which):
		var m := Scenery.material()
		m.set_shader_parameter("tint", [Color("ffb070"), Color("ffd98a"), Color("8fc7d9")][which])
		_fish[which] = m
	return _fish[which]


## A pup as round as a buoy: whiskers, big eyes, two small flippers.
static func friend() -> Node3D:
	if not _kept.has("friend"):
		var s := Soft.new()
		var fur := Color("c9d3da")
		var pale := Color("f4f1ea")
		var dark := Color("2b2836")
		s.ball(Vector3(0, 0.10, 0), Vector3(0.50, 0.52, 0.47), fur, Basis.IDENTITY, 14)
		s.ball(Vector3(0, 0.02, -0.10), Vector3(0.42, 0.42, 0.40), pale, Basis.IDENTITY, 12)
		for i in 7:
			var a := 2.2 + i * 0.62
			s.ball(Vector3(sin(a) * 0.40, 0.36 + 0.10 * sin(i * 2.4), -cos(a) * 0.34), Vector3(0.050, 0.040, 0.050), fur.darkened(0.14), Basis.IDENTITY, 6)
		for side: float in [-1.0, 1.0]:
			s.ball(Vector3(0.180 * side, 0.36, -0.355), Vector3(0.062, 0.078, 0.040), dark, Basis(Vector3.UP, -0.42 * side), 8)
			s.ball(Vector3(0.196 * side, 0.392, -0.390), Vector3(0.020, 0.024, 0.014), MeshKit.glow(Color.WHITE, 0.25), Basis.IDENTITY, 5)
			s.ball(Vector3(0.075 * side, 0.235, -0.440), Vector3(0.092, 0.070, 0.060), pale.lightened(0.3), Basis.IDENTITY, 8)
			s.ball(Vector3(0.275 * side, 0.225, -0.345), Vector3(0.050, 0.030, 0.030), Color("f7a9a4"), Basis(Vector3.UP, -0.6 * side), 6)
			for i in 3:
				var from := Vector3(0.120 * side, 0.240 - 0.022 * i, -0.485)
				s.limb(from, from + Vector3(0.175 * side, 0.030 - 0.030 * i, 0.020), 0.0045, 0.0025, pale, false, 5)
			s.drop(Vector3(0.40 * side, 0.05, -0.10), Vector3(0.68 * side, -0.02, -0.20), 0.13, 0.05, fur.darkened(0.10), true, Vector3.UP)
		s.ball(Vector3(0, 0.292, -0.480), Vector3(0.042, 0.028, 0.026), dark, Basis.IDENTITY, 7)
		s.arc(Transform3D(Basis.IDENTITY, Vector3(-0.030, 0.232, -0.497)), Vector2(0.030, 0.026), PI, TAU, 0.0065, dark, 5)
		s.arc(Transform3D(Basis.IDENTITY, Vector3(0.030, 0.232, -0.497)), Vector2(0.030, 0.026), PI, TAU, 0.0065, dark, 5)
		_kept["friend"] = s.commit()
	var out := Node3D.new()
	var body := MeshInstance3D.new()
	body.mesh = _kept["friend"]
	body.material_override = Critter.felt()
	out.add_child(body)
	return out


## The stone: grey and round, moss on its shoulder, a smooth pale face for the number.
static func boulder() -> ArrayMesh:
	if not _kept.has("boulder"):
		var s := Soft.new()
		var grey := Color("8d949c")
		s.ball(MIDDLE, WIDE, grey, Basis.IDENTITY, 14)
		s.ball(Vector3(-0.52, 0.12, 0.08), Vector3(0.34, 0.26, 0.32), grey.darkened(0.08), Basis.IDENTITY, 9)
		s.ball(Vector3(0.60, 0.08, 0.10), Vector3(0.26, 0.19, 0.25), grey.lightened(0.06), Basis.IDENTITY, 8)
		# The face, as if the sea had worn it.
		s.stamp(func(a: float, b: float) -> Vector3: return round_at(a, b, 0.010), Vector2(0.0, 0.17), Vector2(0.66, 0.54), Color("e3decf"), MIDDLE, Soft.OVAL)
		for i in 11:
			# A cap of moss, a bit to one side, following the round of the stone.
			var a := -0.75 + 0.62 * (i % 4) + 0.2 * sin(i * 2.0)
			var b := 0.98 + 0.17 * (i / 4) + 0.05 * sin(i * 3.1)
			var at := round_at(a - 0.35, b, -0.012)
			var up := ((at - MIDDLE) / (WIDE * WIDE)).normalized()
			s.ball(at, Vector3(0.125, 0.040, 0.105) * (0.85 + 0.3 * fposmod(i * 0.618, 1.0)), [Color("7fa35a"), Color("93b565"), Color("6d9150")][i % 3], Basis(Quaternion(Vector3.UP, up)), 6)
		for i in 5:
			var x := -0.42 + 0.21 * i
			s.ball(Vector3(x + 0.03 * sin(i * 2.0), 0.035, -0.55 - 0.05 * (i % 2)), Vector3(0.075, 0.034, 0.055), [Color("a9b0b5"), Color("d8c7ae"), Color("7f8790"), Color("cbb59a"), Color("b9c0c2")][i], Basis(Vector3.UP, i * 0.8), 6)
		_kept["boulder"] = s.commit()
	return _kept["boulder"]


## A point on the stone: `a` round from the front, `b` up.
static func round_at(a: float, b: float, out := 0.0) -> Vector3:
	var d := Vector3(sin(a) * cos(b), sin(b), -cos(a) * cos(b))
	return MIDDLE + d * WIDE + (d / WIDE).normalized() * out


## Something painted on the middle of its face at this height: -Z looks out, Y up.
static func on_face(high: float) -> Transform3D:
	var d := Vector3(0, sin(high), -cos(high))
	return Transform3D(Basis.looking_at((d / WIDE).normalized(), Vector3.UP), round_at(0.0, high, 0.020))


## A stone's way painted under the number: five little bows, each shorter than the last.
static func hops_painted(paint: Color) -> ArrayMesh:
	var key := "hops%s" % paint
	if not _kept.has(key):
		var s := Soft.new()
		var x := -0.19
		for i in 5:
			var wide := 0.052 * pow(0.80, i)
			s.arc(Transform3D(Basis.IDENTITY, Vector3(x + wide, 0, 0)), Vector2(wide, wide * 0.95), 0.0, PI, 0.0072, paint, 6)
			x += wide * 2.0
		s.ball(Vector3(x + 0.024, 0.006, 0), Vector3(0.018, 0.011, 0.006), paint, Basis.IDENTITY, 6)
		_kept[key] = s.commit()
	return _kept[key]
