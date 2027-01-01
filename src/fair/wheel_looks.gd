class_name WheelLooks
extends RefCounted
## The ferris wheel: two white rims on round wooden legs, eight acorns with a cap for a roof, a ticket
## stand under a striped cloth, a lever, and a post where swim rings wait.

const POST := Vector3(-2.72, 0, 0.42)
const WIDE := 1.10                  # from the middle of the wheel to each rim
const CUP := Vector2(1.16, 0.88)    # an acorn, seen from above
const RIM := 0.74                   # its edge, over its floor
const CAP := 1.96
const NUTS := ["f0b35c", "ee8f74", "8fc4b4", "f4d48a", "e7a0b4", "9fb7e0", "c9d58a", "d9a27c"]
const CREAM := Color("fff0d2")
const WOOD := Color("c98d5e")
const BARK := Color("8a5a42")
const BRASS := Color("dba658")
const CORAL := Color("e8705c")
const MINT := Color("7fbfae")
const BULBS := 24

static var _mesh := {}


static func _once(key: String, build_it: Callable, soft := true) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build_it.call(k)
		if soft:
			k.soften()
		_mesh[key] = k.commit()
	return _mesh[key]


static func build(k: MeshKit, kind: String) -> bool:
	if kind != FairData.WHEEL:
		return false
	frame(k)
	stand(k)
	_join(k, spokes, Transform3D(Basis.IDENTITY, FairWheel.HUB))
	_join(k, lever, Transform3D(Basis(Vector3.RIGHT, -0.5), FairWheel.LEVER + Vector3.UP * 0.66))
	for g in FairWheel.MANY:
		_join(k, acorn.bind(g), Transform3D(Basis.IDENTITY, FairWheel.pin(g, 0.0)))
	return true


static func _join(k: MeshKit, build_it: Callable, at: Transform3D) -> void:
	var part := MeshKit.new()
	build_it.call(part)
	for i in part.verts.size():
		k.verts.append(at * part.verts[i])
		k.norms.append(at.basis * part.norms[i])
	k.cols.append_array(part.cols)


## A closed turned shape that is wider than deep.
static func _turned(k: MeshKit, at: Vector3, rows: Array, col: Callable, sides := 30, round_ := CUP) -> void:
	for j in rows.size() - 1:
		for i in sides:
			var q: Array[Vector3] = []
			for c: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = TAU * c[0] / sides
				var r: Vector2 = rows[c[1]]
				q.append(at + Vector3(cos(a) * r.x * round_.x, r.y, sin(a) * r.x * round_.y))
			var paint: Color = col.call(i, j)
			k.tri(q[0], q[1], q[3], paint)
			k.tri(q[1], q[2], q[3], paint)


# ------------------------------------------------------------------ what stands still

static func frame(k: MeshKit) -> void:
	var hub := FairWheel.HUB
	for s: float in [-1.0, 1.0]:
		var z := hub.z + s * (WIDE + 0.40)
		var top := Vector3(0, hub.y, z)
		for x: float in [-1.0, 1.0]:
			var foot := Vector3(x * 2.02, 0, hub.z + s * (WIDE + 0.62))
			k.rod(foot + (foot - top).normalized() * 0.9, top.lerp(foot, 0.02), 0.155, 0.115, 14, WOOD)
			k.blob(foot + Vector3.UP * 0.05, Vector3(0.27, 0.13, 0.27), BARK, 7, 16)
			for t: float in [0.30, 0.34, 0.66, 0.70]:
				var at := foot.lerp(top, t)
				k.rod(at, at + (top - foot).normalized() * 0.10, 0.158 - 0.03 * t, 0.157 - 0.03 * t, 14, CREAM if fmod(t, 0.2) < 0.11 else CORAL)
		for t: float in [0.36, 0.72]:
			var a := Vector3(-2.02, 0, hub.z + s * (WIDE + 0.62)).lerp(top, t)
			k.rod(a, Vector3(-a.x, a.y, a.z), 0.075, 0.075, 11, WOOD)
		# A shell in front of the hub, a round knob behind it.
		k.blob(top, Vector3(0.36, 0.36, 0.17), BARK, 9, 20)
		k.hoop(top + Vector3(0, 0, s * 0.10), 0.27, 0.045, BRASS, Basis(Vector3.RIGHT, PI * 0.5), 26, 8)
	k.rod(Vector3(0, hub.y, hub.z - WIDE - 0.4), Vector3(0, hub.y, hub.z + WIDE + 0.4), 0.13, 0.13, 14, BRASS)
	CafeLooks.scallop(k, Vector3(0, hub.y - 0.30, hub.z + WIDE + 0.58), 0.62, 0.05, Color("ffd9c4"))
	# The platform, with two low steps and a rope along both sides.
	for x in 7:
		RoundLooks._board(k, Vector3(-1.50 + x * 0.50, FairWheel.DECK - 0.055, 1.24), Vector3(0.475, 0.11, 1.84), 0.05, 0.022, Color("dba676") if x % 2 else Color("d09a69"))
	k.box(Vector3(0, FairWheel.DECK * 0.5 - 0.55, 1.24), Vector3(3.20, FairWheel.DECK + 0.90, 1.60), BARK.darkened(0.25))
	for i in 12:                             # short round logs all round it
		var x := -1.53 + i * 3.06 / 11.0
		k.rod(Vector3(x, -0.9, 2.05), Vector3(x, FairWheel.DECK - 0.11, 2.05), 0.125, 0.120, 10, WOOD.darkened(0.06 * (i % 3)))
	for s: float in [-1.0, 1.0]:
		for i in 6:
			k.rod(Vector3(s * 1.58, -0.9, 0.50 + i * 0.27), Vector3(s * 1.58, FairWheel.DECK - 0.11, 0.50 + i * 0.27), 0.125, 0.120, 10, WOOD.darkened(0.06 * ((i + 1) % 3)))
	RoundLooks._board(k, Vector3(0, 0.155, 2.38), Vector3(2.5, 0.11, 0.48), 0.07, 0.03, Color("dba676"))
	for i in 9:
		k.rod(Vector3(-1.08 + i * 0.27, -0.7, 2.40), Vector3(-1.08 + i * 0.27, 0.10, 2.40), 0.125, 0.120, 10, WOOD.darkened(0.06 * ((i + 2) % 3)))
	for s: float in [-1.0, 1.0]:
		var posts: Array[Vector3] = [Vector3(s * 1.66, FairWheel.DECK, 0.42), Vector3(s * 1.66, FairWheel.DECK, 1.24), Vector3(s * 1.66, FairWheel.DECK, 2.04)]
		for at: Vector3 in posts:
			k.rod(at, at + Vector3.UP * 0.62, 0.050, 0.042, 10, WOOD)
			k.blob(at + Vector3.UP * 0.67, Vector3.ONE * 0.075, CORAL, 7, 13)
		for i in 2:
			var rope: Array[Vector3] = []
			for n in 7:
				var t := n / 6.0
				rope.append(posts[i].lerp(posts[i + 1], t) + Vector3.UP * (0.53 - 0.17 * sin(PI * t)))
			Homely._path(k, rope, 0.024, CREAM)
	# A kerb of round stones says where not to walk.
	for i in 11:
		for s: float in [-1.0, 1.0]:
			if s > 0.0 and absf(-2.5 + i * 0.5) < 1.8:
				continue
			k.blob(Vector3(-2.5 + i * 0.5, 0.05, hub.z + s * 1.12), Vector3(0.20, 0.13, 0.15), Color("cfc4b4").darkened(0.05 * (i % 3)), 5, 11)
	# The foot of the lever and the post for the swim rings.
	KitchenLooks.profile(k, FairWheel.LEVER, [Vector2(0.27, -0.3), Vector2(0.27, 0.05), Vector2(0.20, 0.13), Vector2(0.15, 0.34), Vector2(0.17, 0.58), Vector2(0.13, 0.70), Vector2(0.0, 0.73)], MINT, 1.0, 22)
	k.hoop(FairWheel.LEVER + Vector3.UP * 0.115, 0.215, 0.030, BRASS, Basis.IDENTITY, 24, 7)
	KitchenLooks.profile(k, POST, [Vector2(0.34, -0.3), Vector2(0.34, 0.04), Vector2(0.28, 0.09), Vector2(0.0, 0.10)], BARK, 1.0, 22)
	for i in 9:
		k.rod(POST + Vector3.UP * (0.08 + i * 0.20), POST + Vector3.UP * (0.28 + i * 0.20), 0.072, 0.070, 11, CREAM if i % 2 else CORAL)
	k.blob(POST + Vector3.UP * 1.92, Vector3.ONE * 0.12, BRASS, 8, 15)


static func stand(k: MeshKit) -> void:
	var at := FairWheel.STAND
	KitchenLooks.profile(k, at, [Vector2(0.44, -0.3), Vector2(0.44, 0.05), Vector2(0.40, 0.10), Vector2(0.37, 0.50), Vector2(0.40, 0.84), Vector2(0.48, 0.88), Vector2(0.50, 0.92), Vector2(0.48, 0.96), Vector2(0.0, 0.97)], Color("e8a98c"), 1.0, 30)
	k.hoop(at + Vector3.UP * 0.115, 0.415, 0.028, CREAM, Basis.IDENTITY, 30, 7)
	k.hoop(at + Vector3.UP * 0.80, 0.405, 0.022, CREAM, Basis.IDENTITY, 30, 7)
	# An acorn on its front, so you know what you pay for.
	k.blob(at + Vector3(0, 0.42, 0.385), Vector3(0.13, 0.15, 0.05), Color("f4d48a"), 8, 16)
	k.blob(at + Vector3(0, 0.53, 0.390), Vector3(0.155, 0.075, 0.062), BARK, 7, 16)
	# A roll of tickets, a bell, and a jar for the coins.
	k.hoop(at + Vector3(-0.20, 1.03, 0.08), 0.060, 0.038, Color("f29ac0"), Basis(Vector3.RIGHT, PI * 0.5), 18, 8)
	RoundLooks._board(k, at + Vector3(-0.20, 0.985, 0.25), Vector3(0.10, 0.012, 0.20), 0.01, 0.005, Color("f7b9d2"))
	k.blob(at + Vector3(0.02, 1.01, 0.24), Vector3(0.085, 0.070, 0.085), BRASS, 7, 15)
	k.blob(at + Vector3(0.02, 1.085, 0.24), Vector3.ONE * 0.020, BRASS, 5, 9)
	# The pole and a striped cloth over it.
	k.rod(at + Vector3(0, 0.95, -0.22), at + Vector3(0, 2.02, -0.22), 0.040, 0.034, 10, WOOD)
	var top := at + Vector3(0, 0, -0.12)
	var rows := [Vector2(0.80, 1.72), Vector2(0.83, 1.76), Vector2(0.66, 1.90), Vector2(0.40, 2.03), Vector2(0.14, 2.10), Vector2(0.0, 2.11)]
	_turned(k, top, rows, func(i: int, _j: int) -> Color: return CREAM if (i / 3) % 2 else CORAL, 36, Vector2.ONE)
	_turned(k, top, [Vector2(0.0, 2.06), Vector2(0.62, 1.86), Vector2(0.80, 1.72)], func(i: int, _j: int) -> Color: return (CREAM if (i / 3) % 2 else CORAL).darkened(0.18), 36, Vector2.ONE)
	for i in 12:
		var a := TAU * (i + 0.5) / 12.0
		k.blob(top + Vector3(cos(a) * 0.79, 1.70, sin(a) * 0.79), Vector3(0.19, 0.085, 0.19), CREAM if i % 2 else CORAL, 5, 12)
	k.blob(top + Vector3.UP * 2.16, Vector3.ONE * 0.075, BRASS, 7, 13)


static func jar(k: MeshKit) -> void:
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.085, 0.0), Vector2(0.105, 0.03), Vector2(0.105, 0.15), Vector2(0.085, 0.19), Vector2(0.09, 0.21)], Color.WHITE, 1.0, 20)


static func coins(k: MeshKit, n: int) -> void:
	for i in n:
		var a := i * 2.4
		k.rod(Vector3(cos(a) * 0.045, 0.012 + i * 0.011, sin(a) * 0.045), Vector3(cos(a) * 0.045 + 0.004, 0.022 + i * 0.011, sin(a) * 0.045), 0.038, 0.038, 12, Color("f2c24c"))


## The handle turns about its foot.
static func lever(k: MeshKit) -> void:
	k.rod(Vector3.ZERO, Vector3(0, 0.56, 0), 0.034, 0.028, 11, BRASS)
	k.blob(Vector3(0, 0.62, 0), Vector3.ONE * 0.095, CORAL, 9, 17)


# ------------------------------------------------------------------ what turns

## Everything that is fixed to the wheel, round its hub.
static func spokes(k: MeshKit) -> void:
	var up := Basis(Vector3.RIGHT, PI * 0.5)
	for s: float in [-1.0, 1.0]:
		var z := s * WIDE
		k.hoop(Vector3(0, 0, z), FairWheel.R, 0.085, CREAM, up, 56, 7)
		if s < 0.0:
			k.hoop(Vector3(0, 0, z), FairWheel.R * 0.56, 0.055, MINT, up, 40, 6)
		k.blob(Vector3(0, 0, z), Vector3(0.52, 0.52, 0.12), CORAL, 9, 26)
		for g in FairWheel.MANY:
			var way := Vector3(sin(g * FairWheel.STEP), -cos(g * FairWheel.STEP), 0)
			if s > 0.0:                      # nothing but the rim in front, so you see the sea from up there
				k.blob(way * FairWheel.R + Vector3(0, 0, z), Vector3(0.15, 0.15, 0.12), BRASS, 7, 15)
				continue
			k.rod(way * 0.4 + Vector3(0, 0, z), way * FairWheel.R + Vector3(0, 0, z), 0.062, 0.048, 10, CREAM)
			k.blob(way * FairWheel.R + Vector3(0, 0, z), Vector3(0.15, 0.15, 0.12), BRASS, 7, 15)
			var half := Vector3(sin((g + 0.5) * FairWheel.STEP), -cos((g + 0.5) * FairWheel.STEP), 0)
			for w: float in [-0.5, 0.5]:
				var side := Vector3(sin((g + 0.5 + w) * FairWheel.STEP), -cos((g + 0.5 + w) * FairWheel.STEP), 0)
				k.rod(half * FairWheel.R * 0.56 + Vector3(0, 0, z), side * FairWheel.R * 0.985 + Vector3(0, 0, z), 0.030, 0.030, 8, MINT)
	for g in FairWheel.MANY:
		var way := Vector3(sin(g * FairWheel.STEP), -cos(g * FairWheel.STEP), 0) * FairWheel.R
		k.rod(way - Vector3(0, 0, WIDE), way + Vector3(0, 0, WIDE), 0.046, 0.046, 10, BRASS)
	for g in 5:                              # a star of petals on the front
		var a := TAU * g / 5.0
		k.blob(Vector3(sin(a) * 0.28, cos(a) * 0.28, WIDE + 0.09), Vector3(0.17, 0.17, 0.06), CREAM, 6, 14)
	k.blob(Vector3(0, 0, WIDE + 0.12), Vector3(0.15, 0.15, 0.07), BRASS, 7, 15)


static func bulb_at(i: int, s: float) -> Vector3:
	var a := TAU * (i + 0.5) / BULBS
	return Vector3(sin(a) * (FairWheel.R + 0.02), -cos(a) * (FairWheel.R + 0.02), s * (WIDE + 0.095))


static func bulbs(k: MeshKit) -> void:
	for s: float in [-1.0, 1.0]:
		for i in BULBS:
			k.blob(bulb_at(i, s), Vector3.ONE * 0.058, MeshKit.glow(_shine(i), 0.92), 5, 8)


static func _shine(i: int) -> Color:
	return [Color("ffc25e"), Color("ff8a68"), Color("86e6cc")][i % 3]


## One acorn, hanging from its pin: the nut is a tub to sit in and the cap keeps the rain off.
static func acorn(k: MeshKit, g: int) -> void:
	var nut := Color(NUTS[g % NUTS.size()])
	var low := Vector3(0, -FairWheel.DROP, 0)
	var inside := nut.darkened(0.22)
	_turned(k, low, [Vector2(0.0, -0.20), Vector2(0.14, -0.185), Vector2(0.50, -0.13), Vector2(0.80, 0.03), Vector2(0.95, 0.26), Vector2(1.0, 0.50), Vector2(0.985, RIM - 0.03), Vector2(0.96, RIM), Vector2(0.92, RIM - 0.03), Vector2(0.91, 0.50), Vector2(0.86, 0.24), Vector2(0.76, 0.05), Vector2(0.70, 0.0), Vector2(0.0, 0.0)],
		func(i: int, j: int) -> Color: return inside if j > 7 else (nut.lightened(0.10) if i % 7 < 2 else nut), 28)
	k.blob(low + Vector3(0, -0.22, 0), Vector3(0.075, 0.07, 0.075), nut.darkened(0.25), 6, 12)
	# A bench across the back and its cushion.
	RoundLooks._board(k, low + Vector3(0, FairWheel.SEAT - 0.10, -0.27), Vector3(1.78, 0.14, 0.62), 0.24, 0.05, WOOD)
	RoundLooks._board(k, low + Vector3(0, FairWheel.SEAT - 0.02, -0.25), Vector3(1.66, 0.11, 0.54), 0.22, 0.05, CREAM)
	k.box(low + Vector3(0, 0.13, -0.33), Vector3(1.5, 0.26, 0.10), WOOD)
	# A rim to hold on to, and a small wheel in the middle that turns it by hand.
	_turned(k, low, [Vector2(0.925, RIM), Vector2(0.945, RIM - 0.032), Vector2(0.985, RIM - 0.032), Vector2(1.0, RIM), Vector2(0.985, RIM + 0.034), Vector2(0.945, RIM + 0.034), Vector2(0.925, RIM)], func(_i: int, _j: int) -> Color: return CREAM, 28)
	# Four posts, and the cap with its scales.
	for x: float in [-1.0, 1.0]:
		for z: float in [-1.0, 1.0]:
			var foot := low + Vector3(x * 0.80 * CUP.x, RIM, z * 0.56 * CUP.y)
			k.rod(foot, low + Vector3(x * 0.76 * CUP.x, CAP + 0.06, z * 0.54 * CUP.y), 0.030, 0.030, 9, BRASS)
	var brown := Color("a9704a")
	_turned(k, low, [Vector2(0.0, CAP + 0.20), Vector2(0.82, CAP + 0.08), Vector2(0.98, CAP - 0.02), Vector2(1.03, CAP + 0.02), Vector2(1.03, CAP + 0.09), Vector2(0.99, CAP + 0.21), Vector2(0.88, CAP + 0.35), Vector2(0.58, CAP + 0.44), Vector2(0.20, CAP + 0.47), Vector2(0.0, CAP + 0.47)],
		func(i: int, j: int) -> Color: return brown.darkened(0.25) if j < 2 else (brown if (i / 2 + j) % 2 else brown.lightened(0.10)), 28)
	for row: Array in [[1.00, 0.09, 18], [0.90, 0.28, 14], [0.66, 0.40, 9]]:
		for i in row[2]:
			var a: float = TAU * (i + 0.5 * (int(row[2]) % 2)) / row[2]
			k.blob(low + Vector3(cos(a) * CUP.x * row[0], CAP + row[1], sin(a) * CUP.y * row[0]), Vector3(0.140, 0.058, 0.130), brown.lightened(0.05 * (i % 3)), 4, 8)
	k.rod(low + Vector3.UP * (CAP + 0.42), Vector3(0, 0.02, 0), 0.050, 0.040, 10, BARK)
	k.hoop(Vector3.ZERO, 0.075, 0.028, BARK, Basis(Vector3.RIGHT, PI * 0.5), 16, 7)


## The small wheel in front of the bench. It turns while the big one is turned by hand.
static func crank(k: MeshKit) -> void:
	k.hoop(Vector3.ZERO, 0.135, 0.020, BRASS, Basis.IDENTITY, 22, 7)
	for i in 3:
		var a := TAU * i / 3.0
		k.rod(Vector3.ZERO, Vector3(cos(a), 0, sin(a)) * 0.13, 0.013, 0.013, 7, BRASS)
	k.blob(Vector3(0.135, 0.035, 0), Vector3(0.026, 0.040, 0.026), CORAL, 5, 10)
	k.rod(Vector3(0, -0.52, 0), Vector3.ZERO, 0.030, 0.026, 9, WOOD)


static func lamp(k: MeshKit) -> void:
	k.blob(Vector3(0, -FairWheel.DROP + CAP + 0.06, 0), Vector3(0.10, 0.085, 0.10), MeshKit.glow(Color("ffe2a4"), 0.9), 7, 14)


## For the bubble over somebody's head.
static func small() -> ArrayMesh:
	return _once("small", func(k: MeshKit) -> void: acorn(k, 0))


# ------------------------------------------------------------------ in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	_solid(base, body)
	if Net.dedicated:
		return
	_far(base._mesh(root, _once("frame", frame)))
	base._mesh(root, _once("stand", stand))
	var glass := base._mesh(root, _once("jar", jar), LivelyLooks.glass())
	glass.position = FairWheel.STAND + Vector3(0.22, 0.965, 0.06)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var heap := base._mesh(root, null)
	heap.position = glass.position
	var handle := base._mesh(root, _once("lever", lever))
	handle.position = FairWheel.LEVER + Vector3.UP * 0.66
	var wheel := Node3D.new()
	wheel.position = FairWheel.HUB
	root.add_child(wheel)
	_far(base._mesh(wheel, _once("spokes", spokes)))
	var lights := base._mesh(wheel, _once("bulbs", bulbs), LivelyLooks.lamps())
	_far(lights)
	lights.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var many := MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.use_colors = true
	many.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2(2, 2)
	many.mesh = quad
	many.instance_count = BULBS * 2
	for i in many.instance_count:
		many.set_instance_transform(i, Transform3D(Basis.IDENTITY, bulb_at(i % BULBS, 1.0 if i < BULBS else -1.0)))
		many.set_instance_color(i, _shine(i % BULBS))
		many.set_instance_custom_data(i, Color(1, 0, 0))
	var glow := MultiMeshInstance3D.new()
	glow.multimesh = many
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/fair_glow.gdshader")
	mat.render_priority = 8
	glow.material_override = mat
	glow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glow.extra_cull_margin = 6.0
	glow.visible = false
	wheel.add_child(glow)
	var cups: Array = []
	for g in FairWheel.MANY:
		var cup := Node3D.new()
		root.add_child(cup)
		_far(base._mesh(cup, _once("acorn %d" % g, acorn.bind(g))))
		var bulb := base._mesh(cup, _once("lamp", lamp), LivelyLooks.lamps())
		bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var crank_ := base._mesh(cup, _once("crank", crank))
		crank_.position = CRANK
		cups.append([cup, bulb, crank_])
	var low := base._glow(root, Vector3(0, 2.6, 2.2), Color("ffd6a0"), 7.5, 0.0)
	var high := base._glow(root, FairWheel.HUB + Vector3(0, 0, 2.6), Color("ffcf9a"), 9.0, 0.0)
	for l: OmniLight3D in [low, high]:
		l.visible = false
	p.parts.merge({"wheel": wheel, "cups": cups, "lever": handle, "heap": heap, "bulbs": lights, "glow": glow, "low": low, "high": high, "lit": 0.0}, true)


const CRANK := Vector3(0, -FairWheel.DROP + 0.60, 0.30)


static func _far(mi: MeshInstance3D) -> void:
	Settings.draw_until(mi, 620.0)


static func _solid(base: Base, body: StaticBody3D) -> void:
	var hub := FairWheel.HUB
	base._block(body, Vector3(0, FairWheel.DECK * 0.5 - 0.5, 1.24), Vector3(3.5, FairWheel.DECK + 1.0, 1.84))
	base._block(body, Vector3(0, -0.25, 2.38), Vector3(2.5, 0.92, 0.48))
	var ramp := ConvexPolygonShape3D.new()
	var points := PackedVector3Array()
	for x: float in [-1.25, 1.25]:
		points.append_array([Vector3(x, FairWheel.DECK, 2.12), Vector3(x, 0.0, 2.95), Vector3(x, -0.6, 2.95), Vector3(x, -0.6, 2.12)])
	ramp.points = points
	var slope := CollisionShape3D.new()
	slope.shape = ramp
	body.add_child(slope)
	# Nobody walks or jumps in where the acorns come down.
	base._block(body, Vector3(0, 1.3, hub.z - 0.02), Vector3(5.4, 4.6, 2.16))
	for s: float in [-1.0, 1.0]:
		base._block(body, Vector3(s * 1.68, FairWheel.DECK + 0.55, 1.22), Vector3(0.10, 1.10, 1.72))
		for z: float in [-1.0, 1.0]:
			base._block(body, Vector3(s * 1.95, 0.9, hub.z + z * (WIDE + 0.60)), Vector3(0.30, 2.4, 0.30))
	KitchenLooks._round_shape(body, FairWheel.LEVER + Vector3.UP * 0.55, 0.24, 1.7)
	KitchenLooks._round_shape(body, FairWheel.STAND + Vector3.UP * 0.60, 0.48, 1.8)
	KitchenLooks._round_shape(body, POST + Vector3.UP * 0.9, 0.36, 2.2)


## Every frame: the wheel and its acorns where the clock has them, and the lights.
static func move(w: FairWheel, p: Base.Piece, eye: Vector3, delta: float) -> void:
	var turned := FairWheel.shown(p)
	var wheel: Node3D = p.parts.wheel
	var far := p.pos.distance_squared_to(eye)
	if far > 640.0 ** 2:
		return
	wheel.rotation.z = turned
	var hand: bool = p.data.get("low", false) and FairWheel.speed(p, Clock.now) > 0.0
	for g in FairWheel.MANY:
		var cup: Node3D = p.parts.cups[g][0]
		cup.position = FairWheel.pin(g, turned)
		(p.parts.cups[g][2] as Node3D).rotation.y = turned * 26.0 if hand else 0.0
	var goes := float(FairWheel.spin(p).v1) > 0.0
	var handle: Node3D = p.parts.lever
	handle.rotation.x = lerpf(handle.rotation.x, 0.55 if goes else -0.55, 1.0 - exp(-9.0 * delta))
	var n := mini(14, ceili(FairWheel.jar(p) / 24.0))
	if int(p.parts.get("heaped", -1)) != n:
		p.parts["heaped"] = n
		(p.parts.heap as MeshInstance3D).mesh = _once("coins %d" % n, coins.bind(n)) if n > 0 else null
	var lit: float = move_toward(float(p.parts.lit), 1.0 if w.lit(p) else 0.0, delta * 0.7)
	var was: float = p.parts.lit
	p.parts.lit = lit
	p.parts.glow.visible = lit > 0.01
	p.parts.low.visible = lit > 0.01
	p.parts.high.visible = lit > 0.01
	if lit <= 0.01 and was <= 0.01:
		return
	(p.parts.glow.material_override as ShaderMaterial).set_shader_parameter("lit", lit)
	(p.parts.bulbs as MeshInstance3D).set_instance_shader_parameter("lit", lit)
	(p.parts.low as OmniLight3D).light_energy = 1.5 * lit
	(p.parts.high as OmniLight3D).light_energy = 1.1 * lit
	for g in FairWheel.MANY:
		(p.parts.cups[g][1] as MeshInstance3D).set_instance_shader_parameter("lit", lit * 0.9)
	# A slow wave of light runs round the rim, for whoever likes that.
	var many: MultiMesh = p.parts.glow.multimesh
	for i in many.instance_count:
		var bright := 0.85 if not Settings.now.flashes else 0.72 + 0.28 * sin(Clock.now * 1.1 - TAU * 2.0 * (i % BULBS) / BULBS)
		many.set_instance_custom_data(i, Color(bright, 0, 0))


## Both paws on the small wheel in the acorn.
static func paws_on(c: Critter, p: Base.Piece, side: int) -> void:
	if p.node == null or not p.parts.has("cups"):
		return
	var crank_: Node3D = p.parts.cups[side / 2][2]
	for i in 2:
		var a := PI * i + side * 1.3
		ClosePose.arm_to(c, i, crank_.global_transform * Vector3(cos(a) * 0.135, 0.03, sin(a) * 0.135), 1.0)
