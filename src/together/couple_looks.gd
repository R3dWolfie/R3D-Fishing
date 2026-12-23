class_name CoupleLooks
## Models for the small things two people give each other or leave behind: a woven bracelet, a heart
## locket, a bunch of flowers, a folded note, a jar of days, a picnic, two lanterns, two names in bark.

const GOLD := Color("f0bf58")
const ROSE := Color("e77f86")
const CREAM := Color("fff3da")
const PAPER := Color("fff6e4")
const CORK := Color("c99a62")
const WICKER := Color("c58f55")
const GINGHAM := Color("d96a5e")
const JAR := Vector2(0.185, 0.46)  # the glass: how wide and how high
const FULL := 126                  # paper hearts the jar has room for

static var _kept := {}
static var _glass: StandardMaterial3D


static func _put(k: MeshKit, soft: Soft) -> void:
	k.verts.append_array(soft.verts)
	k.norms.append_array(soft.norms)
	k.cols.append_array(soft.cols)


static func soft_mesh(key: String, build_: Callable) -> ArrayMesh:
	if not _kept.has(key):
		var k := Soft.new()
		build_.call(k)
		_kept[key] = k.commit()
	return _kept[key]


## A puffy heart with the dip on top and a point below, `size` from the middle to its side.
static func heart(k: Soft, at: Vector3, size: float, c: Color, turn := Basis.IDENTITY, fat := 0.42, fine := true) -> void:
	var o := Soft.outline(Soft.HEART)
	var rows: Array = []
	var rings := [Vector2(0.02, 1.0), Vector2(0.45, 0.88), Vector2(0.80, 0.56), Vector2(1.0, 0.0), Vector2(0.80, -0.56), Vector2(0.45, -0.88), Vector2(0.02, -1.0)]
	for ring: Vector2 in rings if fine else [rings[0], rings[3], rings[6]]:
		var row: Array[Vector3] = []
		for p in o:
			row.append(at + turn * Vector3(p.x * ring.x, (p.y - 0.04) * ring.x + 0.04, ring.y * fat) * size)
		rows.append(row)
	k.sheet(rows, func(_i: int, _j: int) -> Color: return c, at, true, false)


# ------------------------------------------------------------------ in the paw

static func item(k: MeshKit, id: String) -> bool:
	var s := Soft.new()
	if id.begins_with(CoupleThings.BOUQUET):
		bunch(k, CoupleThings.flowers_of(id), Vector3(0, -0.05, 0), 1.0, true)
		return true
	match id:
		"woven_bracelet":
			for i in 22:
				var a := TAU * i / 22.0
				var at := Vector3(cos(a) * 0.34, 0.04 * sin(a * 11.0), sin(a) * 0.34)
				s.ball(at, Vector3(0.066, 0.066, 0.066), [ROSE, CREAM, Color("7fc0b2")][i % 3], Basis.IDENTITY, 6)
			heart(s, Vector3(0, 0.0, 0.40), 0.12, GOLD, Basis(Vector3.UP, PI))
		"heart_locket":
			s.ring(Vector3(0, 0.16, 0), Vector2(0.27, 0.10), 0.018, GOLD, Basis(Vector3.RIGHT, 1.35), 1.0)
			heart(s, Vector3(0, -0.17, 0.02), 0.26, GOLD, Basis(Vector3.UP, PI))
			heart(s, Vector3(0, -0.155, 0.075), 0.15, ROSE, Basis(Vector3.UP, PI))
			s.ball(Vector3(0, 0.04, 0.02), Vector3.ONE * 0.035, GOLD, Basis.IDENTITY, 6)
		"note_paper":
			for i in 3:
				s.box(Vector3(0.02 * i, 0.04 * i, 0.012 * i), Vector3(0.62, 0.44, 0.018), PAPER.darkened(0.04 * (2 - i)), Basis(Vector3.BACK, 0.10 * (i - 1)))
			heart(s, Vector3(0.05, 0.09, 0.055), 0.095, ROSE, Basis(Vector3.UP, PI))
			s.drop(Vector3(-0.30, -0.26, 0.09), Vector3(0.32, 0.22, 0.12), 0.05, 0.05, Color("6f9fb8"))
		"lantern_pair":
			for x: float in [-0.24, 0.24]:
				_lantern(s, Vector3(x, -0.12, 0.10 * signf(x)), 0.95, ROSE if x < 0.0 else GOLD)
		_:
			return false
	_put(k, s)
	return true


## A bunch of five: petals in the colours they really have, leaves and a paper cone round the stems.
static func bunch(k: MeshKit, flowers: Array, at: Vector3, size: float, wrapped: bool) -> void:
	var s := Soft.new()
	var green := Color("6f9f5c")
	var spots := [Vector3(0, 0.34, 0), Vector3(-0.17, 0.27, 0.05), Vector3(0.17, 0.28, 0.04), Vector3(-0.08, 0.26, 0.17), Vector3(0.09, 0.25, -0.14)]
	var foot := at + Vector3(0, -0.26, 0) * size
	for i in 5:
		var tone: Color = Items.LIST[flowers[i % flowers.size()]].flower
		var head := at + (spots[i] as Vector3) * size
		s.limb(foot, head, 0.014 * size, 0.012 * size, green, false, 6)
		var up := ((head - foot).normalized() + Vector3((spots[i] as Vector3).x * 1.6, 0, 0.30 + (spots[i] as Vector3).z)).normalized()
		var turn := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, i * 1.3)
		var many := 7 if flowers[i % flowers.size()] in ["daisy", "sunflower"] else 5
		for j in many:
			var a := TAU * j / many
			var out := turn * Vector3(cos(a), 0.42, sin(a))
			s.ball(head + out * 0.070 * size, Vector3(0.064, 0.030, 0.050) * size, tone.lightened(0.06 * (j % 2)), turn * Basis(Vector3.UP, -a) * Basis(Vector3.BACK, 0.55), 6)
		s.ball(head + up * 0.034 * size, Vector3.ONE * 0.044 * size, GOLD if tone.s < 0.75 or tone.h > 0.2 else Color("7a4a32"), Basis.IDENTITY, 6)
	for i in 5:
		var a := TAU * i / 5.0 + 0.4
		s.drop(at + Vector3(cos(a) * 0.05, -0.05, sin(a) * 0.05) * size, at + Vector3(cos(a) * 0.29, 0.17, sin(a) * 0.29) * size, 0.055 * size, 0.018 * size, green.darkened(0.06 * (i % 2)), false, Vector3.UP)
	if wrapped:
		var rows: Array = []
		for row in 4:
			var t := row / 3.0
			var line: Array[Vector3] = []
			for j in 16:
				var a := TAU * j / 16.0
				var wide := lerpf(0.055, 0.25, t) * (1.0 + 0.06 * t * sin(a * 4.0))
				line.append(at + Vector3(cos(a) * wide, lerpf(-0.42, 0.13 + 0.05 * sin(a * 4.0), t), sin(a) * wide) * size)
			rows.append(line)
		s.sheet(rows, func(i: int, _j: int) -> Color: return PAPER if i < 2 else PAPER.lerp(ROSE, 0.22), at + Vector3(0, 0.1, 0) * size)
		s.ring(at + Vector3(0, -0.20, 0) * size, Vector2.ONE * 0.125 * size, 0.022 * size, ROSE)
		s.bow(at + Vector3(0, -0.20, 0.145) * size, 0.10 * size, ROSE, Basis(Vector3.UP, PI))
	_put(k, s)


# ------------------------------------------------------------------ in the house

static func build(k: MeshKit, kind: String) -> bool:
	if kind.begins_with(CoupleThings.JUG):
		var s := Soft.new()
		s.ball(Vector3(0, 0.13, 0), Vector3(0.155, 0.135, 0.155), Color("8fc4cf"), Basis.IDENTITY, 10)
		s.limb(Vector3(0, 0.20, 0), Vector3(0, 0.31, 0), 0.095, 0.105, Color("8fc4cf"), false, 16)
		s.ring(Vector3(0, 0.31, 0), Vector2.ONE * 0.105, 0.016, CREAM)
		s.ring(Vector3(0, 0.13, 0), Vector2.ONE * 0.158, 0.014, CREAM)
		s.chain([Vector3(0.12, 0.27, 0), Vector3(0.21, 0.25, 0), Vector3(0.21, 0.15, 0), Vector3(0.14, 0.11, 0)], [0.02, 0.022, 0.022, 0.018], func(_i: int) -> Color: return Color("8fc4cf").darkened(0.08))
		_put(k, s)
		bunch(k, CoupleThings.flowers_of(kind), Vector3(0, 0.46, 0), 0.98, false)
		return true
	match kind:
		CoupleThings.HEARTS: _jar(k)
		Picnic.KIND:
			var level := func(_x: float, _z: float) -> float: return 0.0
			picnic_cloth(k, level)
			picnic_basket(k, level, [Vector3(-Picnic.SIDE, 0.04, Picnic.MAT), Vector3(Picnic.SIDE, 0.04, Picnic.MAT)])
		_: return false
	return true


## Cork, ribbon and a tag. The glass and the hearts are parts of their own.
static func _jar(k: MeshKit) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0.022, 0), Vector3(0.215, 0.026, 0.215), HomeLooks.OAK, Basis.IDENTITY, 8)
	s.ring(Vector3(0, 0.044, 0), Vector2.ONE * 0.176, 0.015, HomeLooks.HONEY)
	s.limb(Vector3(0, JAR.y + 0.005, 0), Vector3(0, JAR.y + 0.075, 0), 0.125, 0.138, CORK, false, 16)
	s.ball(Vector3(0, JAR.y + 0.075, 0), Vector3(0.138, 0.022, 0.138), CORK.lightened(0.10), Basis.IDENTITY, 8)
	heart(s, Vector3(0, JAR.y + 0.128, 0), 0.052, ROSE)
	s.ring(Vector3(0, JAR.y - 0.028, 0), Vector2.ONE * 0.142, 0.017, ROSE)
	s.bow(Vector3(0, JAR.y - 0.028, 0.158), 0.075, ROSE, Basis(Vector3.UP, PI))
	s.box(Vector3(0.0, 0.15, 0.198), Vector3(0.13, 0.075, 0.010), PAPER, Basis(Vector3.BACK, -0.05))
	heart(s, Vector3(0.0, 0.15, 0.206), 0.024, ROSE)
	_put(k, s)


static func glass() -> StandardMaterial3D:
	if _glass == null:
		_glass = StandardMaterial3D.new()
		_glass.albedo_color = Color(0.80, 0.95, 1.0, 0.13)
		_glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_glass.roughness = 0.12
		_glass.metallic_specular = 0.6
		_glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _glass


static func jar_glass() -> ArrayMesh:
	return soft_mesh("jar", func(k: Soft) -> void:
		var rows: Array = []
		for spot: Vector2 in [Vector2(0.03, 0.10), Vector2(0.045, 0.165), Vector2(0.10, 0.185), Vector2(0.33, 0.185), Vector2(0.40, 0.165), Vector2(0.435, 0.132), Vector2(JAR.y, 0.128)]:
			var row: Array[Vector3] = []
			for j in 20:
				var a := TAU * j / 20.0
				row.append(Vector3(cos(a) * spot.y, spot.x, sin(a) * spot.y))
			rows.append(row)
		k.sheet(rows, func(_i: int, _j: int) -> Color: return Color.WHITE, Vector3(0, 0.25, 0), true, false))


static func paper_heart() -> ArrayMesh:
	return soft_mesh("paper heart", func(k: Soft) -> void: heart(k, Vector3.ZERO, 0.029, Color.WHITE, Basis.IDENTITY, 0.45, false))


## Where the paper hearts lie, one for every day, from the bottom up.
static func heart_at(i: int) -> Transform3D:
	var layer := i / 9
	var n := i % 9
	var a := n * 2.399 + layer * 1.7
	var out := 0.145 * sqrt((n + 0.6) / 9.0)
	var turn := Basis(Vector3.UP, i * 2.1) * Basis(Vector3.RIGHT, PI * 0.5 + 0.5 * sin(i * 3.7))
	return Transform3D(turn, Vector3(cos(a) * out, 0.068 + layer * 0.0235 + 0.006 * sin(i * 5.3), sin(a) * out))


static func furnish_jar(p: Base.Piece) -> void:
	if Net.dedicated or p.node == null or p.parts.has("hearts"):
		return
	var shell := MeshInstance3D.new()
	shell.mesh = jar_glass()
	shell.material_override = glass()
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.node.add_child(shell)
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.mesh = paper_heart()
	many.instance_count = FULL
	many.visible_instance_count = 0
	var tones := [Color("ee8a90"), Color("f7b4a4"), Color("ffd9a0"), Color("f3a0b8"), Color("fff0dc")]
	for i in FULL:
		many.set_instance_transform(i, heart_at(i))
		many.set_instance_color(i, tones[(i * 7 + i / 5) % tones.size()])
	var hearts := MultiMeshInstance3D.new()
	hearts.multimesh = many
	var paint := StandardMaterial3D.new()
	paint.vertex_color_use_as_albedo = true
	paint.vertex_color_is_srgb = true
	paint.roughness = 0.9
	hearts.material_override = paint
	p.node.add_child(hearts)
	p.parts["hearts"] = hearts


## A big soft cloth that follows the ground.
static func picnic_cloth(k: MeshKit, ground: Callable) -> void:
	var s := Soft.new()
	var rows: Array = []
	var size := Picnic.SIZE * 0.5
	for i in 23:
		var row: Array[Vector3] = []
		for j in 27:
			var u := j / 26.0 * 2.0 - 1.0
			var v := i / 22.0 * 2.0 - 1.0
			# Rounded corners, and small creases. The hem comes down to the ground all round.
			var round_ := 1.0 - 0.055 * pow(absf(u * v), 3.0)
			var x := u * size.x * round_
			var z := v * size.z * round_
			var edge := smoothstep(0.93, 1.0, maxf(absf(u), absf(v)))
			var y: float = float(ground.call(x, z)) + lerpf(Picnic.THICK + 0.004 * sin(u * 9.0) * cos(v * 8.0), 0.003, edge)
			row.append(Vector3(x, y, z))
		rows.append(row)
	s.sheet(rows, func(i: int, j: int) -> Color:
		if i in [0, 21] or j in [0, 25]:
			return CREAM
		var one := (i - 1) / 3 % 2 == 0
		var two := (j - 1) / 3 % 2 == 0
		return GINGHAM if one and two else (GINGHAM.lerp(CREAM, 0.48) if one or two else CREAM), Vector3(0, -3, 0), false, true)
	_put(k, s)


## A plump round tub of wicker with a handle, a loaf and a bottle peeking out, and a mat for each plate.
static func picnic_basket(k: MeshKit, ground: Callable, mats: Array[Vector3]) -> void:
	var s := Soft.new()
	var at := Picnic.BASKET + Vector3.UP * (float(ground.call(Picnic.BASKET.x, Picnic.BASKET.z)) + Picnic.THICK)
	for ring in 6:
		s.ring(at + Vector3(0, 0.030 + ring * 0.047, 0), Vector2(0.205 + 0.011 * ring, 0.155 + 0.009 * ring), 0.032, WICKER.darkened(0.08 * (ring % 2)))
	s.ball(at + Vector3(0, 0.035, 0), Vector3(0.20, 0.04, 0.15), WICKER.darkened(0.2))
	s.ball(at + Vector3(0, 0.240, 0), Vector3(0.22, 0.035, 0.17), CREAM)
	s.drop(at + Vector3(-0.12, 0.22, 0.0), at + Vector3(-0.19, 0.45, 0.03), 0.072, 0.066, Color("d99a56"), true)
	s.limb(at + Vector3(0.09, 0.22, 0.02), at + Vector3(0.10, 0.35, 0.02), 0.052, 0.050, Color("6fae8e"), true)
	s.limb(at + Vector3(0.10, 0.35, 0.02), at + Vector3(0.105, 0.45, 0.02), 0.024, 0.022, Color("6fae8e"), true)
	s.ball(at + Vector3(0.105, 0.465, 0.02), Vector3(0.024, 0.02, 0.024), CORK)
	for x: float in [-0.02, 0.03]:
		s.ball(at + Vector3(x, 0.28, 0.07 - x), Vector3.ONE * 0.055, [Color("e2604f"), Color("f2b84b")][int(x > 0.0)])
	var hoop: Array = []
	var fat: Array = []
	for i in 11:
		var a := PI * i / 10.0
		hoop.append(at + Vector3(cos(a) * 0.250, 0.24 + sin(a) * 0.28, -0.02))
		fat.append(0.019)
	s.chain(hoop, fat, func(i: int) -> Color: return WICKER.lightened(0.07 * (i % 2)))
	for spot: Vector3 in mats:
		s.ball(spot - Vector3.UP * 0.014, Vector3(0.23, 0.012, 0.23), Color("7fb8a8"), Basis.IDENTITY, 10)
		s.ball(spot - Vector3.UP * 0.008, Vector3(0.18, 0.012, 0.18), CREAM, Basis.IDENTITY, 10)
	_put(k, s)


# ------------------------------------------------------------------ left behind

static func _lantern(s: Soft, at: Vector3, size: float, tone: Color) -> void:
	s.ball(at + Vector3(0, 0.02, 0) * size, Vector3(0.21, 0.050, 0.21) * size, CREAM, Basis.IDENTITY, 8)
	for i in 6:
		var a := TAU * i / 6.0
		s.drop(at + Vector3(cos(a) * 0.11, 0.03, sin(a) * 0.11) * size, at + Vector3(cos(a) * 0.23, 0.17, sin(a) * 0.23) * size, 0.075 * size, 0.022 * size, tone.lerp(CREAM, 0.25 + 0.2 * (i % 2)), true, Vector3(-cos(a), 0.6, -sin(a)))
	s.ball(at + Vector3(0, 0.19, 0) * size, Vector3(0.115, 0.145, 0.115) * size, MeshKit.glow(Color("ffd183"), 0.85), Basis.IDENTITY, 8)
	s.ball(at + Vector3(0, 0.335, 0) * size, Vector3(0.05, 0.026, 0.05) * size, tone, Basis.IDENTITY, 6)


## One that floats, in one of two colours.
static func lantern(first: bool) -> ArrayMesh:
	return soft_mesh("lantern %s" % first, func(k: Soft) -> void: _lantern(k, Vector3.ZERO, 1.0, ROSE if first else GOLD))


## A folded note with a heart on it. It faces +Z.
static func note() -> ArrayMesh:
	return soft_mesh("note", func(k: Soft) -> void:
		k.box(Vector3(0, 0, 0.008), Vector3(0.23, 0.165, 0.012), PAPER)
		k.box(Vector3(0, 0.034, 0.018), Vector3(0.222, 0.092, 0.010), PAPER.darkened(0.05), Basis(Vector3.RIGHT, 0.10))
		heart(k, Vector3(0, -0.004, 0.028), 0.031, MeshKit.glow(ROSE, 0.10), Basis(Vector3.UP, PI))
		k.ball(Vector3(0, 0.080, 0.020), Vector3(0.017, 0.017, 0.012), Color("7fb8a8"), Basis.IDENTITY, 6))


# ------------------------------------------------------------------ worn

static func trim(named: String, c: Color, fig: Figure, kits: Dictionary) -> void:
	match named:
		"pair_bracelet":
			var k: Soft = kits.arm0
			var end := fig.hands[0]
			var along := end.normalized()
			var side := along.cross(Vector3.RIGHT).normalized()
			var up := along.cross(side).normalized()
			for i in 13:
				var a := TAU * i / 13.0
				k.ball(end - along * 0.050 + (side * cos(a) + up * sin(a)) * 0.088, Vector3.ONE * 0.021, [c, CREAM, c.darkened(0.18)][i % 3], Basis.IDENTITY, 5)
			heart(k, end - along * 0.050 + Vector3(-0.098, 0.0, -0.02), 0.034, GOLD, Basis(Vector3.UP, 1.3))
		"pair_locket":
			var k: Soft = kits.torso
			var y := 0.60
			for i in 15:
				var a := lerpf(-1.35, 1.35, i / 14.0)
				k.ball(fig.body_at(a, y - 0.105 * cos(a / 1.35 * PI * 0.5), 0.016), Vector3.ONE * 0.011, GOLD, Basis.IDENTITY, 5)
			var at := fig.on_body(0.0, 0.468, 0.030)
			heart(k, at, 0.060, GOLD, Basis(Vector3.RIGHT, 0.12))
			heart(k, at + Vector3(0, 0.003, -0.012), 0.036, c, Basis(Vector3.RIGHT, 0.12))
