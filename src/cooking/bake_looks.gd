class_name BakeLooks
## The clay oven, the hand mill, the mixing bowl, tins, bakes and wheat. Built once and cached;
## what moves (fire, smoke, the rising bake, the stone, the spoon, flour puffs) is in bakery.gdshader.

const CLAY := Color("dc8a60")
const CLAY_LIGHT := Color("f2b48c")
const STONE := Color("d4c0a4")
const COBBLE := Color("c2a98d")
const IRON := Color("4a4b59")
const WOOD := Color("c08c61")
const BRASS := Color("dba658")
const CREAM := Color("fff0d2")
const INK := Color("3b2a2c")
const TIN := Color("c3cbcc")
const GLAZE := Color("86bfb3")
const CLOTH := Color("e2c597")
const GRAIN := Color("ecc061")
const STALK := Color("dcb55c")
const GREEN := Color("7fae55")
const EMBER := Color("ff9e4a")

## The oven's door sits on a round porch: centre height, and how far out the door is.
const DOOR_Y := 0.86
const DOOR_Z := 0.90
const RACK := Vector3(0.0, 0.775, 0.765)
const INSIDE_SCALE := 0.27
const STONE_AT := Vector3(-0.06, 0.135, 0.0)
const SACK_AT := Vector3(0.175, 0.04, 0.02)
const SPOUT := Vector3(0.105, 0.105, 0.0)
const BOWL_AT := Vector3(-0.14, 0.04, 0.0)
const TIN_AT := Vector3(0.19, 0.04, 0.0)

static var _mesh := {}
static var _mat: ShaderMaterial


static func mat() -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/bakery.gdshader")
	return _mat


static func _cached(key: String, build: Callable) -> ArrayMesh:
	if not _mesh.has(key):
		var k := MeshKit.new()
		build.call(k)
		_mesh[key] = k.commit()
	return _mesh[key]


## A shape turned on a wheel: (radius, height) points in order round the solid, like
## KitchenLooks.profile, optionally only part of the way round and tipped by `turn`.
static func _lathe(k: MeshKit, at: Vector3, points: Array, col: Color, sides := 24, a0 := 0.0, a1 := TAU, turn := Basis.IDENTITY) -> void:
	var steps := maxi(2, ceili(sides * (a1 - a0) / TAU))
	for j in points.size() - 1:
		var a: Vector2 = points[j]
		var b: Vector2 = points[j + 1]
		var tint := col.lightened(0.045 * sin(j * 0.75))
		for i in steps:
			var from := a0 + (a1 - a0) * i / steps
			var to := a0 + (a1 - a0) * (i + 1) / steps
			var p0 := at + turn * Vector3(cos(from) * a.x, a.y, sin(from) * a.x)
			var p1 := at + turn * Vector3(cos(to) * a.x, a.y, sin(to) * a.x)
			var q0 := at + turn * Vector3(cos(from) * b.x, b.y, sin(from) * b.x)
			var q1 := at + turn * Vector3(cos(to) * b.x, b.y, sin(to) * b.x)
			k.tri(p0, p1, q0, tint)
			k.tri(p1, q1, q0, tint)


static func _parts(k: MeshKit, at: Vector3, count: int, size: float, col: Color, spread: float) -> void:
	k.parts = true
	for i in count:
		var a := i * 2.399
		var p := at + Vector3(cos(a) * spread * (0.4 + 0.6 * fposmod(i * 0.37, 1.0)), 0.01 * (i % 3), sin(a) * spread * 0.6)
		k.away = p
		k.part = fposmod(float(i) * 0.371, 1.0)
		var s := size * (0.75 + 0.25 * (i % 3))
		k.blob(p, Vector3(s, s * 0.86, s), col, 4, 7)


# ---------------------------------------------------------------- pieces

static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"oven":
			_oven(k)
			_door(k)
			_hearth(k)
		"flour_mill":
			_mill_base(k)
			_upper_stone(k, STONE_AT)
			_sack(k, SACK_AT, 0.75)
		"mixing_bowl":
			_bowl_board(k)
			_spoon(k, BOWL_AT)
		SparkMill.KIND:
			SparkMillLooks.whole(k)
		_:
			return false
	return true


static func _oven(k: MeshKit) -> void:
	# A round stone plinth with chubby cobbles round its middle.
	_lathe(k, Vector3.ZERO, [Vector2(0.62, 0.0), Vector2(0.72, 0.012), Vector2(0.76, 0.07), Vector2(0.775, 0.22),
		Vector2(0.755, 0.36), Vector2(0.70, 0.405), Vector2(0.0, 0.41)], STONE, 32)
	for row in 2:
		for i in 22:
			var a := TAU * (i + 0.5 * row) / 22.0
			if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.40:
				continue                          # leave the hearth's mouth clear
			var y := 0.12 + 0.135 * row
			k.blob(Vector3(cos(a) * 0.752, y, sin(a) * 0.752), Vector3(0.118, 0.068, 0.07), COBBLE.lightened(0.07 * ((i + row) % 3)), 6, 10)
	# The dome, like a beehive, patted smooth.
	_lathe(k, Vector3.ZERO, [Vector2(0.70, 0.40), Vector2(0.70, 0.52), Vector2(0.685, 0.70), Vector2(0.64, 0.90),
		Vector2(0.56, 1.08), Vector2(0.44, 1.23), Vector2(0.28, 1.34), Vector2(0.12, 1.39), Vector2(0.0, 1.40)], CLAY, 36)
	Homely._hoop(k, Vector3.UP * 0.43, 0.705, 0.035, CLAY_LIGHT, Basis.IDENTITY, 36)
	# The porch round the door, with a light clay brow.
	var front := Basis(Vector3.RIGHT, PI * 0.5)
	var at := Vector3(0, DOOR_Y, 0)
	_lathe(k, at, [Vector2(0.235, 0.52), Vector2(0.31, 0.52), Vector2(0.325, 0.80), Vector2(0.305, DOOR_Z - 0.01),
		Vector2(0.255, DOOR_Z), Vector2(0.235, DOOR_Z - 0.03), Vector2(0.235, 0.52)], CLAY, 28, 0.0, TAU, front)
	# A soft clay lip round the porch, thumbed smooth.
	Homely._hoop(k, at + Vector3.BACK * (DOOR_Z - 0.02), 0.315, 0.04, CLAY_LIGHT, front, 30)
	# A rack inside, seen through the window.
	for x: float in [-0.1, -0.05, 0.0, 0.05, 0.1]:
		k.rod(RACK + Vector3(x, -0.004, -0.1), RACK + Vector3(x, -0.004, 0.1), 0.006, 0.006, 5, IRON)
	k.rod(RACK + Vector3(-0.16, -0.012, 0), RACK + Vector3(0.16, -0.012, 0), 0.008, 0.008, 5, IRON)
	# Chimney at the back with a little hat.
	var foot := Vector3(0.0, 1.16, -0.38)
	var top := Vector3(0.0, 1.62, -0.44)
	k.rod(foot, top, 0.105, 0.088, 12, CLAY)
	Homely._hoop(k, top + Vector3.DOWN * 0.03, 0.092, 0.022, CLAY_LIGHT, Basis.IDENTITY, 14)
	k.blob(top + Vector3.UP * 0.008, Vector3(0.072, 0.012, 0.072), INK, 4, 10)
	k.blob(top + Vector3.UP * 0.115, Vector3(0.13, 0.035, 0.13), CLAY.darkened(0.08), 4, 12)
	for x: float in [-0.06, 0.06]:
		k.rod(top + Vector3(x, 0.0, 0.0), top + Vector3(x, 0.10, 0.0), 0.011, 0.011, 5, IRON)
	# A wooden peel leans on one side, a little log stack on the other.
	var grip := Vector3(0.66, 1.18, 0.30)
	var blade := Vector3(0.80, 0.50, 0.33)
	k.rod(grip, blade, 0.022, 0.026, 8, WOOD)
	k.blob(grip, Vector3.ONE * 0.03, WOOD.darkened(0.1), 4, 8)
	Homely._soft(k, blade + Vector3(0.025, -0.12, 0.0), Vector3(0.05, 0.30, 0.24), 0.022, WOOD.lightened(0.08), Basis(Vector3.BACK, 0.2))
	for i in 3:
		var y := 0.47 + 0.075 * floorf(i / 2.0)
		var z := -0.05 + 0.09 * (i % 2) + 0.045 * floorf(i / 2.0)
		var log_at := Vector3(-0.66, y, 0.14 + z)
		k.rod(log_at + Vector3(0, 0, -0.17), log_at + Vector3(0, 0, 0.17), 0.04, 0.04, 8, Color("9a7350"))
		k.blob(log_at + Vector3(0, 0, 0.172), Vector3(0.034, 0.034, 0.008), Color("e8d3a8"), 4, 8)


## A round wooden door with a round window, a dark rim and a brass knob.
static func _door(k: MeshKit) -> void:
	var front := Basis(Vector3.RIGHT, PI * 0.5)
	var at := Vector3(0, DOOR_Y, 0)
	_lathe(k, at, [Vector2(0.125, DOOR_Z - 0.015), Vector2(0.27, DOOR_Z - 0.015), Vector2(0.285, DOOR_Z + 0.012),
		Vector2(0.27, DOOR_Z + 0.04), Vector2(0.14, DOOR_Z + 0.045), Vector2(0.125, DOOR_Z + 0.03), Vector2(0.125, DOOR_Z - 0.015)], WOOD, 28, 0.0, TAU, front)
	var face := Vector3(0, DOOR_Y, DOOR_Z + 0.045)
	Homely._hoop(k, face, 0.272, 0.02, WOOD.darkened(0.28), front, 28)
	Homely._hoop(k, face + Vector3.BACK * 0.004, 0.13, 0.016, BRASS, front, 22)
	for x: float in [-0.085, 0.0, 0.085]:
		for s: float in [-1.0, 1.0]:
			var near := 0.15 if x == 0.0 else 0.14
			var far := sqrt(0.255 * 0.255 - x * x) - 0.02
			k.rod(face + Vector3(x, s * near, 0.002), face + Vector3(x, s * far, 0.002), 0.006, 0.006, 4, WOOD.darkened(0.18))

	k.blob(face + Vector3(0.20, -0.02, 0.03), Vector3(0.035, 0.035, 0.03), BRASS, 5, 9)
	for y: float in [-0.16, 0.16]:
		k.rod(face + Vector3(-0.28, y, 0.006), face + Vector3(-0.15, y, 0.006), 0.016, 0.013, 6, WOOD.darkened(0.35))


## The fire's mouth in the plinth, dark inside.
static func _hearth(k: MeshKit) -> void:
	var mouth := Vector3(0, 0.185, 0.752)
	k.blob(mouth, Vector3(0.20, 0.125, 0.035), INK, 6, 14)
	Homely._hoop(k, mouth + Vector3.BACK * 0.012, 0.205, 0.022, IRON, Basis(Vector3.RIGHT, PI * 0.5), 20)
	k.blob(mouth + Vector3(0, -0.105, 0.03), Vector3(0.24, 0.025, 0.06), IRON.lightened(0.1), 4, 12)


static func _embers(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.0, 0.0), Vector3(0.16, 0.045, 0.03), MeshKit.glow(Color("d9582f"), 0.55), 5, 12)
	for i in 5:
		k.blob(Vector3(-0.12 + i * 0.06, 0.02 + 0.012 * sin(i * 1.7), 0.02), Vector3(0.026, 0.02, 0.016), MeshKit.glow(EMBER, 0.6), 4, 7)


## The warm back of the oven, seen through the window. Glows while the fire lasts.
static func _back_glow(k: MeshKit) -> void:
	_lathe(k, Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.236, 0.0)], MeshKit.glow(Color("e9713a"), 0.85), 24, 0.0, TAU, Basis(Vector3.RIGHT, -PI * 0.5))
	# The sooty lining of the porch, warm orange while the fire burns.
	_lathe(k, Vector3.ZERO, [Vector2(0.231, DOOR_Z - 0.67), Vector2(0.231, -0.01)], MeshKit.glow(Color("8c4a33"), 0.6), 28, 0.0, TAU, Basis(Vector3.RIGHT, PI * 0.5))


static func _smoke(k: MeshKit) -> void:
	_parts(k, Vector3.ZERO, 5, 0.075, Color("f2ebe3"), 0.04)


static func _flour_puff(k: MeshKit) -> void:
	_parts(k, Vector3.ZERO, 9, 0.034, Color("fdf9f1"), 0.05)


static func _mill_base(k: MeshKit) -> void:
	Homely._soft(k, Vector3(0, 0.02, 0), Vector3(0.60, 0.04, 0.34), 0.018, WOOD)
	for x: float in [-0.25, 0.25]:
		for z: float in [-0.13, 0.13]:
			k.blob(Vector3(x, 0.002, z), Vector3(0.04, 0.012, 0.035), INK, 4, 7)
	var low := STONE_AT + Vector3.DOWN * 0.095
	_lathe(k, low, [Vector2(0.12, 0.0), Vector2(0.145, 0.004), Vector2(0.16, 0.03), Vector2(0.162, 0.07), Vector2(0.15, 0.095), Vector2(0.0, 0.095)], STONE.darkened(0.06), 22)
	# A stone lip and a little wooden chute down to the sack.
	Homely._soft(k, STONE_AT + Vector3(0.15, -0.05, 0), Vector3(0.07, 0.03, 0.07), 0.012, STONE.darkened(0.1))
	k.rod(STONE_AT + Vector3(0.17, -0.045, 0), SPOUT + Vector3(0.0, -0.01, 0), 0.02, 0.022, 8, WOOD.darkened(0.12))
	for i in 5:
		var a := i * 1.7
		k.blob(Vector3(0.06 + 0.03 * cos(a), 0.044, 0.1 + 0.03 * sin(a)), Vector3(0.022, 0.006, 0.018), Color("f8f1e3"), 3, 6)


## The top stone and its handle, turned about its own middle.
static func _upper_stone(k: MeshKit, at: Vector3) -> void:
	_lathe(k, at, [Vector2(0.0, 0.0), Vector2(0.14, 0.0), Vector2(0.152, 0.016), Vector2(0.153, 0.072), Vector2(0.138, 0.094),
		Vector2(0.055, 0.10), Vector2(0.042, 0.082), Vector2(0.0, 0.078)], STONE, 22)
	Homely._hoop(k, at + Vector3.UP * 0.045, 0.155, 0.011, IRON, Basis.IDENTITY, 22)
	k.blob(at + Vector3.UP * 0.079, Vector3(0.04, 0.006, 0.04), STONE.darkened(0.35), 4, 10)
	var peg := at + Vector3(0.098, 0.09, 0.0)
	k.rod(peg, peg + Vector3(0.0, 0.13, 0.0), 0.017, 0.015, 8, WOOD)
	k.blob(peg + Vector3(0.0, 0.14, 0.0), Vector3(0.03, 0.026, 0.03), WOOD.lightened(0.1), 5, 9)
	Homely._hoop(k, peg + Vector3.UP * 0.01, 0.022, 0.006, BRASS, Basis.IDENTITY, 10)


static func _grains(k: MeshKit, at: Vector3, count: int) -> void:
	for i in count:
		var a := i * 2.399
		var r := 0.012 + 0.008 * (i % 3)
		k.blob(at + Vector3(cos(a) * r, 0.006 * (i % 2), sin(a) * r), Vector3(0.008, 0.006, 0.012), GRAIN.lightened(0.06 * (i % 3)), 3, 5)


## A soft cloth sack; its fill is a scale set by the flour inside.
static func _sack(k: MeshKit, at: Vector3, fill: float) -> void:
	var h := 0.05 + 0.07 * fill
	k.blob(at + Vector3.UP * h * 0.55, Vector3(0.075 + 0.015 * fill, h * 0.6, 0.068 + 0.012 * fill), CLOTH, 6, 12)
	var neck := at + Vector3.UP * (h * 1.05)
	k.blob(neck, Vector3(0.042, 0.02, 0.04), CLOTH.darkened(0.06), 4, 10)
	Homely._hoop(k, neck + Vector3.DOWN * 0.012, 0.036, 0.006, Color("cf5b4f"), Basis.IDENTITY, 12)
	k.blob(neck + Vector3.UP * 0.018, Vector3(0.05, 0.012, 0.048), CLOTH.lightened(0.04), 4, 10)
	if fill > 0.01:
		k.blob(neck + Vector3.UP * 0.026, Vector3(0.035, 0.012, 0.033), Color("fffaf0"), 4, 9)


static func _bowl_board(k: MeshKit) -> void:
	Homely._soft(k, Vector3(0, 0.02, 0), Vector3(0.70, 0.04, 0.40), 0.02, WOOD.lightened(0.12))
	for x: float in [-0.27, 0.27]:
		for z: float in [-0.15, 0.15]:
			k.blob(Vector3(x, 0.002, z), Vector3(0.045, 0.012, 0.04), INK, 4, 7)
	for i in 7:
		var a := i * 2.1
		k.blob(Vector3(0.05 + 0.05 * cos(a), 0.043, 0.06 + 0.06 * sin(a)), Vector3(0.02, 0.004, 0.016), Color("fbf4e6"), 3, 6)
	# A chubby glazed bowl: mint outside, cream inside, a painted band.
	_lathe(k, BOWL_AT, [Vector2(0.075, 0.0), Vector2(0.09, 0.006), Vector2(0.14, 0.04), Vector2(0.168, 0.09), Vector2(0.176, 0.128)], GLAZE, 26)
	_lathe(k, BOWL_AT, [Vector2(0.176, 0.128), Vector2(0.17, 0.142), Vector2(0.157, 0.138), Vector2(0.152, 0.11), Vector2(0.128, 0.06),
		Vector2(0.08, 0.03), Vector2(0.0, 0.027)], CREAM, 26)
	Homely._hoop(k, BOWL_AT + Vector3.UP * 0.085, 0.163, 0.008, Color("f2b27c"), Basis.IDENTITY, 26)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		k.blob(BOWL_AT + Vector3(cos(a) * 0.162, 0.064, sin(a) * 0.162), Vector3(0.014, 0.014, 0.014), CREAM, 4, 6)
	# A little stand for the recipe card.
	Homely._soft(k, Vector3(0.07, 0.055, -0.16), Vector3(0.15, 0.03, 0.05), 0.01, WOOD.darkened(0.1))
	var lean := Basis(Vector3.RIGHT, -0.22)
	Homely._soft(k, Vector3(0.07, 0.12, -0.172), Vector3(0.15, 0.11, 0.012), 0.005, CREAM, lean)


## The wooden spoon, turned about the bowl's middle.
static func _spoon(k: MeshKit, at: Vector3) -> void:
	var bowl_tip := at + Vector3(0.075, 0.07, 0.0)
	k.blob(bowl_tip, Vector3(0.034, 0.014, 0.026), WOOD, 5, 9)
	k.rod(bowl_tip + Vector3(0.015, 0.01, 0), at + Vector3(0.15, 0.27, 0.035), 0.009, 0.012, 7, WOOD)
	k.blob(at + Vector3(0.15, 0.27, 0.035), Vector3.ONE * 0.014, WOOD.lightened(0.1), 4, 7)


# ---------------------------------------------------------------- in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	match p.kind:
		"oven":
			base._mesh(root, _cached("oven_body", func(k: MeshKit) -> void:
				_oven(k)
				_door(k)
				_hearth(k)))
			KitchenLooks._round_shape(body, Vector3(0, 0.70, 0), 0.76, 1.40)
			KitchenLooks._pick(base, p, root, "hearth", BakeRules.HEARTH, Vector3(0.46, 0.30, 0.14))
			KitchenLooks._pick(base, p, root, "oven", Vector3(0, DOOR_Y, DOOR_Z), Vector3(0.58, 0.58, 0.16))
			var flame := base._mesh(root, KitchenLooks._cached("fire", KitchenLooks._flames), KitchenLooks.move())
			flame.position = Vector3(0, 0.085, 0.805)
			flame.scale = Vector3.ONE * 0.78
			p.parts.flame = flame
			p.parts.embers = _moving(base, root, "oven_embers", _embers, Vector3(0, 0.115, 0.79))
			p.parts.glow = _moving(base, root, "oven_glow", _back_glow, Vector3(0, DOOR_Y, 0.668))
			var smoke := _moving(base, root, "oven_smoke", _smoke, Vector3(0, 1.74, -0.44))
			smoke.custom_aabb = AABB(Vector3(-0.4, -0.2, -0.4), Vector3(0.8, 1.6, 0.8))
			smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts.smoke = smoke
			var inside := Node3D.new()
			inside.position = RACK
			root.add_child(inside)
			p.parts.inside = inside
		"flour_mill":
			base._mesh(root, _cached("mill_base", _mill_base))
			base._block(body, Vector3(0, 0.12, 0), Vector3(0.58, 0.24, 0.34))
			KitchenLooks._pick(base, p, root, "mill", BakeRules.MILL, Vector3(0.60, 0.40, 0.36))
			p.parts.stone = _moving(base, root, "mill_stone", _upper_stone.bind(Vector3.ZERO), STONE_AT)
			var grains := base._mesh(root, _cached("mill_grains", _grains.bind(Vector3.ZERO, 14)))
			grains.position = STONE_AT + Vector3.UP * 0.084
			p.parts.grains = grains
			var sack := base._mesh(root, _cached("mill_sack", _sack.bind(Vector3.ZERO, 1.0)))
			sack.position = SACK_AT
			p.parts.sack = sack
			var puff := _moving(base, root, "mill_puff", _flour_puff, SACK_AT + Vector3(0, 0.15, 0))
			puff.custom_aabb = AABB(Vector3(-0.2, -0.1, -0.2), Vector3(0.4, 0.4, 0.4))
			puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			p.parts.puff = puff
		"mixing_bowl":
			base._mesh(root, _cached("bowl_board", _bowl_board))
			base._block(body, Vector3(0, 0.08, 0), Vector3(0.70, 0.16, 0.40))
			KitchenLooks._pick(base, p, root, "bowl", Vector3(0, 0.14, 0), Vector3(0.72, 0.30, 0.42))
			p.parts.spoon = _moving(base, root, "bowl_spoon", _spoon.bind(Vector3.ZERO), BOWL_AT)
			var batter := Node3D.new()
			batter.position = BOWL_AT
			root.add_child(batter)
			p.parts.batter = batter
			var tin := Node3D.new()
			tin.position = TIN_AT
			root.add_child(tin)
			p.parts.tin = tin
			var label := Label3D.new()
			label.position = Vector3(0.07, 0.124, -0.162)
			label.rotation.x = -0.22
			label.font = UiKit.FONT
			label.pixel_size = 0.00072
			label.font_size = 24
			label.modulate = KitchenLooks.INK
			label.outline_size = 0
			label.width = 190
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			root.add_child(label)
			p.parts.card_text = label
		SparkMill.KIND:
			SparkMillLooks.furnish(base, p, root, body)


static func _moving(base: Base, root: Node3D, key: String, build: Callable, at: Vector3) -> MeshInstance3D:
	var m := base._mesh(root, _cached(key, build), mat())
	m.position = at
	return m


static func dress(base: Base, p: Base.Piece) -> void:
	match p.kind:
		"oven":
			_dress_oven(base, p)
		"flour_mill":
			_dress_mill(base, p)
		"mixing_bowl":
			_dress_bowl(base, p)
		SparkMill.KIND:
			SparkMillLooks.dress(base, p)


static func _dress_oven(base: Base, p: Base.Piece) -> void:
	var d := p.data
	var start := float(d.get("fire_start", -100.0))
	var end := float(d.get("fire_until", -100.0))
	var flame: MeshInstance3D = p.parts.flame
	flame.visible = end >= Clock.now - 0.8
	flame.set_instance_shader_parameter("cooking", Vector4(1, 0, 0, end))
	flame.set_instance_shader_parameter("kitchen_pose", Vector4(0, 0, p.id, 0))
	for part: String in ["embers", "glow", "smoke"]:
		var m: MeshInstance3D = p.parts[part]
		m.set_instance_shader_parameter("bake_clock", Vector4(5 if part == "smoke" else 1, start, 0, end))
		m.set_instance_shader_parameter("bake_pose", Vector4(0, 0, p.id * 0.37, 0))
	var tin: Dictionary = d.get("tin", {})
	var inside: Node3D = p.parts.inside
	var bake: String = tin.get("bake", "")
	if inside.get_meta("bake", "") != bake:
		inside.set_meta("bake", bake)
		KitchenLooks._clear(inside)
		if not Baking.spec(bake).is_empty():
			var holder := base._mesh(inside, tin_mesh(bake, false))
			holder.scale = Vector3.ONE * INSIDE_SCALE
			var body := base._mesh(inside, _cached("rise:" + bake, _body.bind(bake)), mat())
			body.scale = Vector3.ONE * INSIDE_SCALE
			body.name = "Bake"
			if _near_ear(base, p.pos):
				Sfx.play_at("door", p.pos + Vector3(0, DOOR_Y, DOOR_Z), -14.0, 1.3, 10.0)
		elif _near_ear(base, p.pos) and Clock.now - float(d.get("door_at", -10.0)) < 0.5:
			Sfx.play_at("door", p.pos + Vector3(0, DOOR_Y, DOOR_Z), -14.0, 1.15, 10.0)
	if inside.has_node("Bake"):
		var m: MeshInstance3D = inside.get_node("Bake")
		m.set_instance_shader_parameter("bake_clock", Vector4(2, start, float(d.get("fire_heat", 0.0)) - float(tin.heat), end))
		m.set_instance_shader_parameter("bake_batter", Baking.batter(_needs(bake)))


static func _dress_mill(base: Base, p: Base.Piece) -> void:
	var m := BakeRules.mill(p)
	var stone: MeshInstance3D = p.parts.stone
	stone.set_instance_shader_parameter("bake_clock", Vector4(3, float(m.get("turn_at", -10.0)), 0, 0))
	stone.set_instance_shader_parameter("bake_pose", Vector4(float(m.get("spin", 0.0)), float(m.get("spin_was", m.get("spin", 0.0))), 0, 0))
	var grains: MeshInstance3D = p.parts.grains
	var wheat := int(m.get("wheat", 0))
	grains.visible = wheat > 0
	grains.scale = Vector3(1, 0.6 + 0.4 * wheat, 1)
	var fill := float(m.get("flour", 0)) / BakeRules.SACK
	var sack: MeshInstance3D = p.parts.sack
	sack.scale = Vector3(0.82 + 0.18 * fill, 0.42 + 0.58 * fill, 0.82 + 0.18 * fill)
	var puff_at := float(m.get("puff_at", -10.0))
	var puff: MeshInstance3D = p.parts.puff
	puff.set_instance_shader_parameter("bake_clock", Vector4(4, puff_at, 0, 0))
	if Clock.now - puff_at < 0.3 and p.parts.get("puffed", -10.0) != puff_at:
		p.parts.puffed = puff_at
		if _near_ear(base, p.pos):
			Sfx.play_at("pour", p.pos + SPOUT, -16.0, 1.4, 8.0)


static func _dress_bowl(base: Base, p: Base.Piece) -> void:
	var b := BakeRules.bowl(p)
	var food: Array = b.get("food", [])
	var turns := mini(int(b.get("turns", 0)), BakeRules.MIX_TURNS)
	var spoon: MeshInstance3D = p.parts.spoon
	spoon.set_instance_shader_parameter("bake_clock", Vector4(3, float(b.get("mix_at", -10.0)), 0, 0))
	spoon.set_instance_shader_parameter("bake_pose", Vector4(float(b.get("spin", 0.0)), float(b.get("spin_was", b.get("spin", 0.0))), 0, 0))
	var root: Node3D = p.parts.batter
	var key := [food, turns]
	if root.get_meta("seen", []) != key:
		var old: Array = root.get_meta("seen", [[], 0])
		root.set_meta("seen", key.duplicate(true))
		KitchenLooks._clear(root)
		if not food.is_empty():
			var m := base._mesh(root, _cached("batter:%s:%d" % [str(food), turns], _batter.bind(food, turns)), mat())
			m.name = "Batter"
			if food.size() > old[0].size() and _near_ear(base, p.pos):
				Sfx.play_at("plop", p.pos + BOWL_AT, -12.0, 1.1, 8.0)
	if root.has_node("Batter"):
		var m: MeshInstance3D = root.get_node("Batter")
		m.set_instance_shader_parameter("bake_clock", Vector4(6, float(b.get("mix_at", -10.0)), 0, 0))
		m.set_instance_shader_parameter("bake_pose", Vector4(float(b.get("spin", 0.0)), float(b.get("spin_was", b.get("spin", 0.0))), 0, 0))
	var bake := Baking.pick(food)
	var ready := BakeRules.mixed(b)
	var tin_root: Node3D = p.parts.tin
	var tin_key := "%s:%s" % [bake, ready]
	if tin_root.get_meta("seen", "") != tin_key:
		tin_root.set_meta("seen", tin_key)
		KitchenLooks._clear(tin_root)
		if not bake.is_empty():
			var m := base._mesh(tin_root, tin_mesh(bake, ready))
			var box := m.mesh.get_aabb()
			var size := 0.25 / maxf(maxf(box.size.x, box.size.z), 0.001)
			m.scale = Vector3.ONE * size
			m.position.y = -box.position.y * size
			if Baking.spec(bake).tin == "loaf":
				m.rotation.y = PI * 0.5
	var card: String = p.data.get("card", "")
	var label: Label3D = p.parts.card_text
	var text: String = Baking.spec(card).get("name", "Recipes")
	if label.text != text:
		label.text = text


## Lumps of what went in, sinking into one colour as the spoon goes round.
static func _batter(k: MeshKit, food: Array, turns: int) -> void:
	var smooth := float(turns) / BakeRules.MIX_TURNS
	var level := 0.045 + 0.016 * food.size()
	var r := 0.085 + 0.06 * clampf((level - 0.03) / 0.08, 0.0, 1.0)
	var mixed := Baking.batter(food)
	var first := Baking.color_of(food[0].id)
	k.blob(Vector3(0, level, 0), Vector3(r, 0.012, r), first.lerp(mixed, clampf(smooth + 0.25, 0.0, 1.0)), 5, 20)
	if turns >= BakeRules.MIX_TURNS:
		Homely._hoop(k, Vector3(0, level + 0.008, 0), r * 0.55, 0.005, mixed.lightened(0.12), Basis.IDENTITY, 18)
		k.blob(Vector3(0.0, level + 0.01, 0.0), Vector3(0.025, 0.006, 0.025), mixed.lightened(0.18), 4, 8)
		return
	var lumps := 3 - turns
	for i in food.size():
		var col := Baking.color_of(food[i].id).lerp(mixed, smooth)
		for j in lumps:
			var a := (i * 3 + j) * 2.399
			var at := Vector3(cos(a) * r * 0.55, level + 0.01, sin(a) * r * 0.55)
			var s := 0.022 * (1.0 - smooth * 0.5)
			k.blob(at, Vector3(s, s * 0.7, s), col, 4, 7)


static func _near_ear(base: Base, at: Vector3) -> bool:
	return KitchenLooks._near_ear(base, at)


static func _needs(bake: String) -> Array:
	var food: Array = []
	for id: String in Baking.spec(bake).needs:
		food.append({"id": "catch:sprat" if id == Baking.ANY_FISH else id})
	if food.is_empty():
		food = [{"id": "flour"}, {"id": "egg"}]
	return food


# ---------------------------------------------------------------- tins, bakes, slices

static func tin_mesh(bake: String, filled: bool) -> ArrayMesh:
	return _cached("tin:%s:%s" % [bake, filled], _tin.bind(bake, filled))


static func _tin(k: MeshKit, bake: String, filled: bool) -> void:
	var spec: Dictionary = Baking.spec(bake)
	var batter := Baking.batter(_needs(bake))
	match spec.tin:
		"loaf":
			Homely._soft(k, Vector3(0, 0.13, 0), Vector3(0.86, 0.26, 0.46), 0.07, TIN)
			Homely._soft(k, Vector3(0, 0.262, 0), Vector3(0.92, 0.03, 0.52), 0.014, TIN.lightened(0.1))
			for x: float in [-0.5, 0.5]:
				Homely._hoop(k, Vector3(x * 1.02, 0.2, 0), 0.05, 0.012, TIN.darkened(0.15), Basis(Vector3.BACK, PI * 0.5), 10)
			if filled:
				Homely._soft(k, Vector3(0, 0.27, 0), Vector3(0.78, 0.04, 0.38), 0.02, batter)
		"cake":
			_lathe(k, Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.38, 0.0), Vector2(0.40, 0.02), Vector2(0.40, 0.21), Vector2(0.42, 0.22),
				Vector2(0.415, 0.24), Vector2(0.38, 0.235), Vector2(0.38, 0.03), Vector2(0.0, 0.03)], TIN, 28)
			Homely._hoop(k, Vector3.UP * 0.1, 0.401, 0.008, TIN.darkened(0.12), Basis.IDENTITY, 28)
			if filled:
				k.blob(Vector3.UP * 0.19, Vector3(0.37, 0.03, 0.37), batter, 5, 24)
		"pie":
			_pie_dish(k)
			Homely._hoop(k, Vector3.UP * 0.135, 0.40, 0.03, Color(spec.crust).lerp(CREAM, 0.55), Basis.IDENTITY, 26)
			if filled:
				k.blob(Vector3.UP * 0.12, Vector3(0.37, 0.025, 0.37), Color(spec.top).lerp(batter, 0.4), 5, 24)
		_:
			Homely._soft(k, Vector3(0, 0.03, 0), Vector3(0.92, 0.06, 0.66), 0.025, TIN)
			Homely._soft(k, Vector3(0, 0.066, 0), Vector3(0.86, 0.02, 0.60), 0.008, TIN.darkened(0.08))
			if filled:
				for i in Baking.TRAY:
					var at := Vector3(-0.21 + 0.42 * (i % 2), 0.09, -0.15 + 0.3 * floorf(i / 2.0))
					k.blob(at, Vector3(0.13, 0.05, 0.12), batter.lightened(0.05 * (i % 2)), 5, 10)


static func _pie_dish(k: MeshKit) -> void:
	_lathe(k, Vector3.ZERO, [Vector2(0.0, 0.0), Vector2(0.30, 0.0), Vector2(0.42, 0.10), Vector2(0.455, 0.125),
		Vector2(0.44, 0.142), Vector2(0.40, 0.124), Vector2(0.30, 0.035), Vector2(0.0, 0.035)], Color("f4d7b0"), 28)
	for i in 20:
		var a := TAU * i / 20.0
		k.blob(Vector3(cos(a) * 0.447, 0.133, sin(a) * 0.447), Vector3(0.026, 0.016, 0.026), Color("6fa7c6"), 3, 6)


## Crust, crumb and the top at this rating: pale for two stars, dark for one.
static func _tones(bake: String, stars: int) -> Array[Color]:
	var spec: Dictionary = Baking.spec(bake)
	var crust := Color(spec.crust)
	var crumb := Color(spec.crumb)
	var top := Color(spec.top)
	if stars == 2:
		crust = crust.lerp(crumb, 0.38).lightened(0.05)
	elif stars == 1:
		crust = crust.darkened(0.45)
		top = top.darkened(0.22)
	return [crust, crumb, top]


## Just the bake, as it goes in: golden colours that the shader starts pale.
static func _body(k: MeshKit, bake: String) -> void:
	var spec: Dictionary = Baking.spec(bake)
	var tone := _tones(bake, 3)
	match spec.tin:
		"loaf":
			_loaf(k, Vector3(0, 0.13, 0), bake, tone, Baking.SLICES, true)
		"cake":
			_round(k, Vector3(0, 0.12, 0), bake, tone, Baking.SLICES, true)
		"pie":
			_round(k, Vector3(0, 0.035, 0), bake, tone, Baking.SLICES, true)
		_ when bake.begins_with(OwnDish.MARK):
			OwnDishLooks.on_tray(k, bake)
		_:
			for i in Baking.TRAY:
				_piece(k, Vector3(-0.21 + 0.42 * (i % 2), 0.07, -0.15 + 0.3 * floorf(i / 2.0)), bake, tone, true)


## A bake on its plate, board or dish, for the pack, the paws and the table.
static func dish(id: String) -> ArrayMesh:
	return _cached(id, _dish.bind(id))


static func _dish(k: MeshKit, id: String) -> void:
	var bits := id.split(":")
	var bake := bits[1]
	if not Baking.BAKES.has(bake):
		DishLooks._plate(k, false, DishLooks.RIM)
		return
	var tone := _tones(bake, bits[2].to_int())
	var tin: String = Baking.BAKES[bake].tin
	match bits[0]:
		"whole":
			_whole(k, bake, tone, Baking.SLICES)
		"slice":
			DishLooks._plate(k, false, DishLooks.RIM.lerp(tone[2], 0.4))
			if tin == "loaf":
				_loaf_slice(k, Vector3(0, 0.084, 0), bake, tone)
			else:
				var lift := 0.08 if tin == "cake" else 0.04
				_round(k, Vector3(-0.17, lift, 0.0), bake, tone, 1, false, true)
		_:
			DishLooks._plate(k, false, DishLooks.RIM.lerp(tone[2], 0.4))
			_piece(k, Vector3(-0.1, 0.09, 0.04), bake, tone, false)
			_piece(k, Vector3(0.13, 0.09, -0.06), bake, tone, false)


## A whole bake with some slices gone, standing on a table.
static func on_table(whole_id: String, left: int) -> ArrayMesh:
	var info: Dictionary = Items.LIST.get(whole_id, {})
	var bake: String = info.get("bake", "")
	if not Baking.BAKES.has(bake):
		return DishLooks.mesh(info.get("dish", "whole:x:1"))
	left = clampi(left, 1, Baking.SLICES)
	if left == Baking.SLICES:
		return dish(info.dish)
	return _cached("table:%s:%d" % [whole_id, left], func(k: MeshKit) -> void: _whole(k, bake, _tones(bake, info.stars), left))


static func _whole(k: MeshKit, bake: String, tone: Array[Color], left: int) -> void:
	match Baking.BAKES[bake].tin:
		"loaf":
			Homely._soft(k, Vector3(0, 0.03, 0), Vector3(0.98, 0.06, 0.52), 0.025, WOOD.lightened(0.1))
			Homely._hoop(k, Vector3(0.53, 0.04, 0.0), 0.04, 0.012, WOOD.darkened(0.1), Basis(Vector3.BACK, PI * 0.5), 10)
			_loaf(k, Vector3(0, 0.06, 0), bake, tone, left, false)
		"cake":
			DishLooks._plate(k, false, Color("e2a2a8"))
			_round(k, Vector3(0, 0.08, 0), bake, tone, left, false)
		_:
			_pie_dish(k)
			_round(k, Vector3.ZERO, bake, tone, left, false)


## Cakes and pies are six wedges round the middle. The first slice taken leaves from angle 0;
## the last wedge keeps the decoration that matters most, like the honey cake's bee.
static func _round(k: MeshKit, at: Vector3, bake: String, tone: Array[Color], left: int, plain: bool, single := false) -> void:
	var spec: Dictionary = Baking.BAKES[bake]
	var pie: bool = spec.tin == "pie"
	var step := TAU / Baking.SLICES
	var a0 := -step * 0.5 if single else step * (Baking.SLICES - left)
	var a1 := step * 0.5 if single else TAU
	var side: Array
	var lid: Array
	if pie:
		side = [Vector2(0.0, 0.035), Vector2(0.36, 0.035), Vector2(0.40, 0.11), Vector2(0.405, 0.15)]
		lid = [Vector2(0.405, 0.15), Vector2(0.37, 0.168), Vector2(0.0, 0.172)]
	else:
		side = [Vector2(0.0, 0.0), Vector2(0.34, 0.0), Vector2(0.36, 0.028), Vector2(0.365, 0.235)]
		lid = [Vector2(0.365, 0.235), Vector2(0.35, 0.282), Vector2(0.31, 0.30), Vector2(0.0, 0.302)]
	var crust: Color = tone[0]
	var crumb: Color = tone[1]
	var top: Color = crust if plain and not pie else tone[2]
	_lathe(k, at, side, crust, 36, a0, a1)
	_lathe(k, at, lid, top, 36, a0, a1)
	if left < Baking.SLICES or single:
		var outline: Array = side + lid.slice(1)
		var mid := (a0 + a1) * 0.5
		var inside := at + Vector3(cos(mid) * 0.16, 0.12, sin(mid) * 0.16)
		for a: float in [a0, a1]:
			var dir := Vector3(cos(a), 0, sin(a))
			for i in range(1, outline.size() - 1):
				var p0: Vector2 = outline[0]
				var p1: Vector2 = outline[i]
				var p2: Vector2 = outline[i + 1]
				k.tri_out(at + dir * p0.x + Vector3.UP * p0.y, at + dir * p1.x + Vector3.UP * p1.y, at + dir * p2.x + Vector3.UP * p2.y, crumb, inside)
			if not pie:
				# A layer of filling through the middle of the cake.
				var normal := Vector3(-sin(a), 0, cos(a)) * (-1.0 if a == a0 else 1.0)
				var out := normal * 0.003
				k.quad_out(at + dir * 0.02 + Vector3.UP * 0.12 + out, at + dir * 0.35 + Vector3.UP * 0.12 + out,
					at + dir * 0.35 + Vector3.UP * 0.145 + out, at + dir * 0.02 + Vector3.UP * 0.145 + out, tone[2].lerp(crumb, 0.3), inside)
	if plain:
		if pie:
			for i in 24:
				var a := TAU * (i + 0.5) / 24.0
				k.blob(at + Vector3(cos(a) * 0.385, 0.158, sin(a) * 0.385), Vector3(0.034, 0.02, 0.03), crust, 3, 6)
		return
	var first := 0 if single else Baking.SLICES - left
	for w in range(first, Baking.SLICES if not single else 1):
		var mid := (a0 + a1) * 0.5 if single else step * (w + 0.5)
		_decorate(k, at, bake, tone, mid, step, w == Baking.SLICES - 1 or single)


## The little things on top of one wedge.
static func _decorate(k: MeshKit, at: Vector3, bake: String, tone: Array[Color], mid: float, step: float, last: bool) -> void:
	var deco: String = Baking.BAKES[bake].deco
	var out := Vector3(cos(mid), 0, sin(mid))
	var top: Color = tone[2]
	var pie: bool = Baking.BAKES[bake].tin == "pie"
	if pie:
		for i in 4:
			var a := mid + step * (-0.375 + 0.25 * i)
			k.blob(at + Vector3(cos(a) * 0.385, 0.158, sin(a) * 0.385), Vector3(0.034, 0.02, 0.03), tone[0], 3, 6)
	match deco:
		"bee":
			for s: float in [-0.22, 0.22]:
				var a := mid + step * s
				var foot := at + Vector3(cos(a) * 0.362, 0.27, sin(a) * 0.362)
				k.rod(foot, foot + Vector3.DOWN * (0.07 + 0.04 * absf(sin(mid * 3.0 + s))), 0.024, 0.018, 7, top)
				k.blob(foot + Vector3.DOWN * (0.08 + 0.04 * absf(sin(mid * 3.0 + s))), Vector3.ONE * 0.022, top, 4, 7)
			k.blob(at + out * 0.2 + Vector3.UP * 0.305, Vector3(0.05, 0.008, 0.05), top.lightened(0.15), 4, 8)
			if last:
				_bee(k, at + out * 0.17 + Vector3.UP * 0.33, mid + PI * 0.5)
		"carrots":
			var c := at + out * 0.27 + Vector3.UP * 0.31
			k.rod(c + Vector3(0, 0.0, 0), c + out * 0.07 + Vector3.UP * 0.012, 0.018, 0.004, 7, Color("f2803e"))
			for j in 3:
				var leaf := c - out * 0.01 + Vector3(0, 0.01, 0)
				k.rod(leaf, leaf + Vector3(cos(j * 2.0) * 0.02, 0.03, sin(j * 2.0) * 0.02), 0.005, 0.003, 4, GREEN)
			k.blob(at + out * 0.14 + Vector3.UP * 0.305, Vector3(0.03, 0.012, 0.03), Color("fff8ee"), 4, 7)
		"cocoa":
			k.blob(at + out * 0.25 + Vector3.UP * 0.315, Vector3(0.026, 0.016, 0.04), Color("7a4a33"), 4, 8)
			Homely._path(k, [at + out * 0.08 + Vector3.UP * 0.305, at + out * 0.18 + Vector3(0, 0.307, 0) + Vector3(-out.z, 0, out.x) * 0.04,
				at + out * 0.3 + Vector3.UP * 0.304], 0.008, top.lightened(0.25))
		"cream":
			k.blob(at + out * 0.22 + Vector3.UP * 0.18, Vector3(0.045, 0.03, 0.045), Color("fffaf0"), 5, 8)
			k.blob(at + out * 0.22 + Vector3.UP * 0.21, Vector3(0.02, 0.025, 0.02), Color("fffaf0"), 4, 6)
		"fish":
			Homely._path(k, [at + out * 0.12 + Vector3.UP * 0.175, at + out * 0.3 + Vector3.UP * 0.176], 0.01, tone[0].lightened(0.15))
			if last:
				var fish := at + out * 0.2 + Vector3.UP * 0.185
				var side := Vector3(-out.z, 0, out.x)
				k.blob(fish, Vector3(0.07, 0.016, 0.07) * Vector3(1, 1, 1), top.lightened(0.12), 4, 9)
				k.tri_out(fish + side * 0.06, fish + side * 0.11 + out * 0.035 + Vector3.UP * 0.004, fish + side * 0.11 - out * 0.035 + Vector3.UP * 0.004, top.lightened(0.12), fish + Vector3.DOWN)
				k.blob(fish - side * 0.035 + out * 0.012 + Vector3.UP * 0.012, Vector3.ONE * 0.008, INK, 3, 5)
		"lemons":
			var wheel := at + out * 0.22 + Vector3.UP * 0.305
			k.blob(wheel, Vector3(0.05, 0.014, 0.05), Color("f2c935"), 4, 10)
			k.blob(wheel + Vector3.UP * 0.007, Vector3(0.039, 0.009, 0.039), Color("fff3b0"), 4, 10)
			k.blob(wheel + out * 0.07 + Vector3.UP * 0.004, Vector3(0.014, 0.01, 0.014), Color("7fb35a"), 3, 6)
		"lattice":
			# Crossed pastry strips over the whole pie, each slice keeping its own share.
			for along: Vector3 in [Vector3.RIGHT, Vector3.BACK]:
				var side := Vector3(-along.z, 0, along.x)
				for c: float in [-0.24, -0.12, 0.0, 0.12, 0.24]:
					var run := []
					for i in 25:
						var p := side * c + along * (-0.36 + 0.03 * i)
						var inside := Vector2(p.x, p.z).length() < 0.34 and absf(wrapf(atan2(p.z, p.x) - mid, -PI, PI)) < step * 0.5
						if inside:
							run.append(p)
						if (not inside or i == 24) and run.size() > 1:
							k.rod(at + run[0] + Vector3.UP * 0.178, at + run[-1] + Vector3.UP * 0.178, 0.014, 0.014, 6, tone[0].lightened(0.12))
						if not inside:
							run = []
		"dust", "score", "glaze", "chips", "toasted", "lumps":
			pass


## The honey cake's bee: icing body, chocolate stripes, two cream wings and a little face.
static func _bee(k: MeshKit, at: Vector3, facing: float) -> void:
	var turn := Basis(Vector3.UP, facing)
	var s := 1.4
	var yellow := Color("ffd447")
	var stripe := Color("4a2e22")
	at += Vector3.UP * 0.014
	k.blob(at, Vector3(0.05, 0.038, 0.038) * s, yellow, 6, 10)
	for x: float in [-0.012, 0.018]:
		Homely._hoop(k, at + turn * Vector3(x * s, 0, 0), 0.036 * s, 0.008 * s, stripe, turn * Basis(Vector3.BACK, PI * 0.5), 12)
	k.blob(at + turn * Vector3(0.047 * s, 0.006 * s, 0), Vector3(0.022, 0.024, 0.024) * s, yellow, 4, 8)
	for z: float in [-0.012, 0.012]:
		k.blob(at + turn * Vector3(0.061 * s, 0.014 * s, z * s), Vector3.ONE * 0.0065 * s, INK, 3, 5)
	for z: float in [-1.0, 1.0]:
		k.blob(at + turn * Vector3(-0.004, 0.042, z * 0.028) * s, Vector3(0.024, 0.008, 0.032) * s, Color("fffdf7"), 4, 8)
	k.rod(at + turn * Vector3(-0.05 * s, 0, 0), at + turn * Vector3(-0.068 * s, -0.004, 0), 0.008 * s, 0.002, 5, stripe)


## Loaves are six slices along their length; the first slice taken leaves the +x end.
static func _loaf(k: MeshKit, at: Vector3, bake: String, tone: Array[Color], left: int, plain: bool) -> void:
	var deco: String = Baking.BAKES[bake].deco
	var shape := _loaf_shape()
	var length := 0.80
	var w := length / Baking.SLICES
	var x0 := -length * 0.5
	var x1 := x0 + w * left
	var centre := at + Vector3((x0 + x1) * 0.5, 0.14, 0)
	for i in shape.size():
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % shape.size()]
		var col: Color = tone[0].darkened(0.12) if i == 0 else tone[0].lightened(0.04 * sin(i * 1.3))
		k.quad_out(at + Vector3(x0, a.y, a.x), at + Vector3(x1, a.y, a.x), at + Vector3(x1, b.y, b.x), at + Vector3(x0, b.y, b.x), col, centre)
	# A rounded crust at the far end, crumb showing where it has been cut.
	var apex := at + Vector3(x0 - 0.07, 0.13, 0)
	for i in shape.size():
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % shape.size()]
		k.tri_out(at + Vector3(x0, a.y, a.x), at + Vector3(x0, b.y, b.x), apex, tone[0], centre)
		if left < Baking.SLICES:
			k.tri_out(at + Vector3(x1, a.y, a.x), at + Vector3(x1, b.y, b.x), at + Vector3(x1, 0.14, 0), tone[1], centre)
		else:
			k.tri_out(at + Vector3(x1, a.y, a.x), at + Vector3(x1, b.y, b.x), at + Vector3(x1 + 0.07, 0.13, 0), tone[0], centre)
	if plain:
		return
	for s in left:
		var x := x0 + w * (s + 0.5)
		if deco == "score":
			k.rod(at + Vector3(x - 0.04, 0.29, -0.09), at + Vector3(x + 0.04, 0.3, 0.09), 0.012, 0.012, 6, tone[2])
		elif deco == "dust":
			for j in 3:
				k.blob(at + Vector3(x + 0.03 * sin(s * 3.0 + j), 0.302, -0.08 + 0.08 * j), Vector3(0.024, 0.006, 0.02), tone[2], 3, 6)


static func _loaf_shape() -> Array:
	# (z, y) round the loaf's cross-section.
	return [Vector2(-0.17, 0.0), Vector2(0.17, 0.0), Vector2(0.20, 0.06), Vector2(0.205, 0.15), Vector2(0.18, 0.23),
		Vector2(0.12, 0.285), Vector2(0.0, 0.305), Vector2(-0.12, 0.285), Vector2(-0.18, 0.23), Vector2(-0.205, 0.15), Vector2(-0.20, 0.06)]


## One slice of bread lying on its plate, crumb up.
static func _loaf_slice(k: MeshKit, at: Vector3, bake: String, tone: Array[Color]) -> void:
	var shape := _loaf_shape()
	var thick := 0.055
	var centre := at + Vector3(0, thick * 0.5, 0.0)
	for i in shape.size():
		var a: Vector2 = shape[i]
		var b: Vector2 = shape[(i + 1) % shape.size()]
		var pa := at + Vector3(a.x * 1.3, 0, 0.2 - a.y * 1.3)
		var pb := at + Vector3(b.x * 1.3, 0, 0.2 - b.y * 1.3)
		k.quad_out(pa, pb, pb + Vector3.UP * thick, pa + Vector3.UP * thick, tone[0], centre)
		k.tri_out(pa + Vector3.UP * thick, pb + Vector3.UP * thick, at + Vector3(0, thick, 0.0), tone[1], centre)
		k.tri_out(pa, pb, at + Vector3(0, 0, 0.0), tone[1], centre)
	if Baking.BAKES[bake].deco == "dust":
		k.blob(at + Vector3(0.0, thick + 0.003, -0.15), Vector3(0.03, 0.004, 0.012), tone[2], 3, 6)


## One bun, cookie or macaroon.
static func _piece(k: MeshKit, at: Vector3, bake: String, tone: Array[Color], plain: bool) -> void:
	var deco: String = Baking.BAKES[bake].deco
	match deco:
		"chips":
			k.blob(at + Vector3.UP * 0.02, Vector3(0.15, 0.04, 0.15), tone[0], 5, 14)
			if not plain:
				for i in 6:
					var a := i * 2.399
					k.blob(at + Vector3(cos(a) * 0.08, 0.055, sin(a) * 0.08), Vector3(0.022, 0.014, 0.022), tone[2], 3, 6)
		"toasted":
			k.blob(at + Vector3.UP * 0.05, Vector3(0.11, 0.08, 0.11), tone[1], 5, 12, 0.0, null, tone[0])
			k.blob(at + Vector3.UP * 0.12, Vector3(0.05, 0.03, 0.05), tone[0], 4, 8)
			if not plain:
				for i in 5:
					var a := i * 1.3
					k.blob(at + Vector3(cos(a) * 0.07, 0.07 + 0.02 * (i % 2), sin(a) * 0.07), Vector3(0.012, 0.03, 0.012), tone[2], 3, 5)
		"lumps":
			k.blob(at + Vector3.UP * 0.06, Vector3(0.13, 0.08, 0.12), tone[0], 5, 11)
			k.blob(at + Vector3(0.05, 0.11, 0.02), Vector3(0.06, 0.045, 0.06), tone[0].lightened(0.06), 4, 8)
		_:
			k.blob(at + Vector3.UP * 0.065, Vector3(0.14, 0.09, 0.14), tone[0], 6, 14, 0.0, null, tone[0].darkened(0.15))
			if not plain:
				k.blob(at + Vector3.UP * 0.135, Vector3(0.09, 0.025, 0.09), tone[2], 4, 12)
				k.blob(at + Vector3(0.03, 0.155, -0.02), Vector3(0.025, 0.008, 0.02), Color("fff6dc"), 3, 6)


# ---------------------------------------------------------------- items and the crop

static func item(k: MeshKit, id: String) -> bool:
	if Items.LIST.get(id, {}).has("tin"):
		var tin := tin_mesh(Items.LIST[id].tin, true)
		var arrays := tin.surface_get_arrays(0)
		k.verts.append_array(arrays[Mesh.ARRAY_VERTEX])
		k.norms.append_array(arrays[Mesh.ARRAY_NORMAL])
		k.cols.append_array(arrays[Mesh.ARRAY_COLOR])
		return true
	match id:
		"wheat":
			for i in 4:
				var a := -0.3 + 0.2 * i
				var foot := Vector3(-0.4, -0.12 + 0.03 * (i % 2), -0.06 + 0.04 * i)
				var top := foot + Vector3(cos(a) * 0.62, 0.30 + 0.06 * sin(i * 1.7), sin(a) * 0.2)
				k.rod(foot, top, 0.016, 0.012, 5, STALK)
				_ear(k, top, (top - foot).normalized(), 0.22, GRAIN)
			Homely._hoop(k, Vector3(-0.2, 0.0, 0.0), 0.05, 0.018, Color("d9574b"), Basis(Vector3.BACK, PI * 0.5 - 0.4), 12)
		"seed_wheat":
			k.blob(Vector3(0, -0.12, 0), Vector3(0.3, 0.26, 0.26), Color("d9c39a"), 6, 12)
			k.blob(Vector3(0, 0.13, 0), Vector3(0.14, 0.06, 0.13), Color("cdb68e"), 4, 10)
			Homely._hoop(k, Vector3(0, 0.1, 0), 0.12, 0.022, Color("7fae55"), Basis.IDENTITY, 12)
			for i in 9:
				var a := i * 2.399
				k.blob(Vector3(cos(a) * 0.12, 0.2 + 0.02 * (i % 3), sin(a) * 0.1), Vector3(0.035, 0.026, 0.05), GRAIN, 3, 6)
			_ear(k, Vector3(0.0, 0.18, 0.0), Vector3(0.3, 1.0, 0.0).normalized(), 0.22, GRAIN)
		"flour":
			_sack(k, Vector3(0, -0.45, 0), 1.0)
			var arrays := k.commit().surface_get_arrays(0)
			k.verts = PackedVector3Array()
			k.norms = PackedVector3Array()
			k.cols = PackedColorArray()
			for i in arrays[Mesh.ARRAY_VERTEX].size():
				k.verts.append(arrays[Mesh.ARRAY_VERTEX][i] * 4.2 + Vector3(0, 1.4, 0))
				k.norms.append(arrays[Mesh.ARRAY_NORMAL][i])
				k.cols.append(arrays[Mesh.ARRAY_COLOR][i])
		_:
			return false
	return true


## An ear of wheat: two rows of plump grains and fine whiskers.
static func _ear(k: MeshKit, foot: Vector3, up: Vector3, length: float, col: Color, awns := true) -> void:
	var side := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var grains := 7
	for i in grains:
		var t := float(i) / (grains - 1)
		var at := foot + up * (length * (0.12 + 0.82 * t))
		var w := length * 0.16 * (1.0 - 0.45 * t)
		for s: float in [-1.0, 1.0]:
			var g := at + side * s * w * 0.55
			k.blob(g, Vector3(w * 0.62, length * 0.085, w * 0.62), col.lightened(0.05 * (i % 2)), 3, 6)
			if awns and i % 2 == 0:
				k.rod(g, g + (up * 0.9 + side * s * 0.35).normalized() * length * 0.45, length * 0.012, length * 0.004, 3, col.lightened(0.15))
	k.blob(foot + up * length, Vector3.ONE * length * 0.06, col, 3, 6)


## Wheat in a bed: green shoots, tall stalks, then heavy golden ears that nod in the wind.
static func crop(k: MeshKit, id: String, step: int) -> bool:
	if id != Baking.CROP:
		return false
	var tall: float = [0.12, 0.26, 0.44, 0.56, 0.62][step]
	var stalk := GREEN.lerp(STALK, [0.0, 0.0, 0.15, 0.55, 1.0][step])
	var ear_col := GREEN.lerp(GRAIN, [0.0, 0.0, 0.2, 0.6, 1.0][step])
	var stems: int = [4, 6, 7, 8, 9][step]
	for i in stems:
		var a := i * 2.399
		var r := 0.025 + 0.05 * fposmod(i * 0.43, 1.0)
		var foot := Vector3(cos(a) * r, 0.0, sin(a) * r)
		var lean := Vector3(cos(a) * 0.09, 0.0, sin(a) * 0.09) * (0.6 + 0.4 * (i % 2))
		var h := tall * (0.82 + 0.18 * fposmod(i * 0.61, 1.0))
		if step < 2:
			# Young blades, soft and curling outwards.
			var tip := foot + lean * 1.4 + Vector3.UP * h
			k.rod(foot, foot.lerp(tip, 0.55) + lean * 0.2, 0.012, 0.009, 4, stalk.lightened(0.05 * (i % 2)))
			k.rod(foot.lerp(tip, 0.55) + lean * 0.2, tip, 0.009, 0.003, 4, stalk.lightened(0.08))
			continue
		var top := foot + lean + Vector3.UP * h
		k.rod(foot, top, 0.011, 0.008, 4, stalk.lightened(0.04 * (i % 3)))
		var leaf_at := foot + (top - foot) * 0.35
		k.rod(leaf_at, leaf_at + lean * 1.1 + Vector3(-sin(a), 0, cos(a)) * 0.06 + Vector3.UP * 0.05, 0.01, 0.003, 4, GREEN.lerp(stalk, 0.5))
		var droop: float = [0.0, 0.0, 0.05, 0.18, 0.42][step]
		var up := (Vector3.UP + lean.normalized() * droop).normalized()
		_ear(k, top, up, [0.0, 0.0, 0.07, 0.10, 0.12][step], ear_col, step >= 3)
	# A few blades round the foot.
	for i in 5:
		var a := i * 1.26 + 0.4
		var out := Vector3(cos(a), 0, sin(a))
		k.rod(out * 0.02, out * 0.09 + Vector3.UP * minf(0.14, tall * 0.5), 0.01, 0.003, 4, GREEN.darkened(0.06 * (i % 2)))
	return true
