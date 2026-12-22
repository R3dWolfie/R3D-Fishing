class_name SparkMillLooks
## A chubby enamel mill on a little board: a glass hopper you can see the wheat in, a stone
## that a copper motor turns, a porthole that glows warm while it runs, a curly cable tail
## and a cloth sack that fills at the spout. Every moving part runs from the shared clock.

const ENAMEL := Color("8cc7ae")
const CREAM := Color("fff0d2")
const COPPER := Color("d98a52")
const BRASS := Color("dba658")
const WOOD := Color("c99a6c")
const INK := Color("3b2a2c")
const STONE := Color("d4c0a4")
const AMBER := Color("ffb85c")

const DRUM := Vector3(-0.02, 0.04, -0.02)
const STONE_AT := Vector3(-0.02, 0.268, -0.02)
const HOPPER_AT := Vector3(-0.02, 0.35, -0.02)
const SACK_AT := Vector3(0.19, 0.04, 0.09)
const SPOUT := Vector3(0.185, 0.2, 0.085)
const MOTOR := Vector3(-0.205, 0.1, -0.01)
const EYE := Vector3(-0.02, 0.135, 0.132)
const BULB := Vector3(-0.205, 0.148, -0.01)


static func whole(k: MeshKit) -> void:
	_body(k)
	_stone(k, STONE_AT)
	_hopper(k, true)
	BakeLooks._sack(k, SACK_AT, 0.6)


static func _body(k: MeshKit) -> void:
	# A rounded board on four little feet.
	Homely._soft(k, Vector3(0, 0.02, 0), Vector3(0.56, 0.04, 0.42), 0.02, WOOD)
	for x: float in [-0.23, 0.23]:
		for z: float in [-0.16, 0.16]:
			k.blob(Vector3(x, 0.002, z), Vector3(0.04, 0.012, 0.036), INK, 4, 7)
	# The enamel drum, plump in the middle, with a cream band and copper studs.
	BakeLooks._lathe(k, DRUM, [Vector2(0.11, 0.0), Vector2(0.135, 0.006), Vector2(0.152, 0.045), Vector2(0.158, 0.11),
		Vector2(0.152, 0.17), Vector2(0.138, 0.195), Vector2(0.0, 0.2)], ENAMEL, 26)
	Homely._hoop(k, DRUM + Vector3.UP * 0.035, 0.148, 0.009, CREAM, Basis.IDENTITY, 26)
	Homely._hoop(k, DRUM + Vector3.UP * 0.178, 0.146, 0.007, CREAM, Basis.IDENTITY, 26)
	for i in 10:
		var a := TAU * i / 10.0 + 0.3
		if absf(wrapf(a - PI * 0.5, -PI, PI)) < 0.45:
			continue                          # the porthole sits there
		k.blob(DRUM + Vector3(cos(a) * 0.157, 0.11, sin(a) * 0.157), Vector3.ONE * 0.011, COPPER, 3, 6)
	# The porthole's brass rim; the glowing glass inside is its own part.
	var face := Basis(Vector3.RIGHT, PI * 0.5)
	Homely._hoop(k, EYE + Vector3(0, 0, 0.012), 0.04, 0.01, BRASS, face, 18)
	# The bed stone the top stone turns on.
	BakeLooks._lathe(k, STONE_AT + Vector3.DOWN * 0.03, [Vector2(0.0, 0.0), Vector2(0.135, 0.0), Vector2(0.142, 0.01),
		Vector2(0.14, 0.026), Vector2(0.0, 0.03)], STONE.darkened(0.12), 22)
	# Two copper arms hold the hopper over the stone.
	for s: float in [-1.0, 1.0]:
		var foot := DRUM + Vector3(s * 0.15, 0.17, 0.0)
		var top := HOPPER_AT + Vector3(s * 0.075, 0.02, 0.0)
		k.rod(foot, foot + Vector3(s * 0.02, 0.1, 0), 0.011, 0.011, 7, COPPER)
		k.rod(foot + Vector3(s * 0.02, 0.1, 0), top, 0.011, 0.01, 7, COPPER)
		k.blob(top, Vector3.ONE * 0.016, BRASS, 3, 7)
	Homely._hoop(k, HOPPER_AT + Vector3.UP * 0.02, 0.075, 0.012, COPPER, Basis.IDENTITY, 18)
	Homely._hoop(k, HOPPER_AT + Vector3.UP * 0.128, 0.124, 0.008, COPPER, Basis.IDENTITY, 22)
	# A wide copper chute out of the drum, with a lip over the sack.
	var root := DRUM + Vector3(0.12, 0.165, 0.065)
	k.rod(root, SPOUT, 0.026, 0.022, 10, COPPER)
	k.rod(SPOUT, SPOUT + Vector3(0.012, -0.03, 0.006), 0.022, 0.026, 10, COPPER.darkened(0.06))
	Homely._hoop(k, root.lerp(SPOUT, 0.2), 0.027, 0.006, BRASS, Basis(Vector3.FORWARD, PI * 0.5) * Basis(Vector3.UP, 0.4), 10)
	# The motor: a round copper can wound with brass, lying beside the drum.
	var along := Vector3(0, 0, 0.065)
	k.rod(MOTOR - along, MOTOR + along, 0.05, 0.05, 14, COPPER.lightened(0.05))
	for z: float in [-0.07, 0.07]:
		k.blob(MOTOR + Vector3(0, 0, z), Vector3(0.046, 0.046, 0.016), BRASS, 4, 10)
	k.blob(MOTOR + Vector3(0, 0, 0.083), Vector3.ONE * 0.012, BRASS.darkened(0.15), 3, 6)
	for i in 3:
		Homely._hoop(k, MOTOR + Vector3(0, 0, -0.03 + i * 0.03), 0.052, 0.006, BRASS.darkened(0.1), Basis(Vector3.RIGHT, PI * 0.5), 14)
	k.blob(MOTOR + Vector3(0, -0.052, 0), Vector3(0.04, 0.012, 0.055), COPPER.darkened(0.2), 3, 8)
	# A curly cable tail out of the back, so it looks like it wants plugging in.
	var last := MOTOR + Vector3(0, -0.01, -0.07)
	for i in 14:
		var t := (i + 1) / 14.0
		var a := t * TAU * 2.2
		var next := MOTOR + Vector3(-0.025 * sin(a) - t * 0.03, -0.012 - t * 0.058 + 0.018 * cos(a), -0.08 - t * 0.09)
		k.rod(last, next, 0.007, 0.007, 6, INK.lightened(0.15))
		last = next
	k.blob(last + Vector3(0, -0.004, -0.006), Vector3(0.018, 0.014, 0.024), BRASS, 4, 7)


## The top stone, turned about its own middle, with a wooden peg to turn it by hand.
static func _stone(k: MeshKit, at: Vector3) -> void:
	BakeLooks._lathe(k, at, [Vector2(0.0, 0.0), Vector2(0.128, 0.0), Vector2(0.137, 0.012), Vector2(0.138, 0.04),
		Vector2(0.126, 0.054), Vector2(0.04, 0.058), Vector2(0.032, 0.048), Vector2(0.0, 0.046)], STONE.darkened(0.04), 22)
	Homely._hoop(k, at + Vector3.UP * 0.026, 0.14, 0.008, COPPER.darkened(0.15), Basis.IDENTITY, 22)
	for i in 8:
		var a := TAU * i / 8.0
		k.blob(at + Vector3(cos(a) * 0.137, 0.026, sin(a) * 0.137), Vector3.ONE * 0.01, BRASS, 3, 5)
		k.blob(at + Vector3(cos(a + 0.4) * 0.09, 0.056, sin(a + 0.4) * 0.09), Vector3(0.02, 0.004, 0.007), STONE.darkened(0.25), 3, 5)
	var peg := at + Vector3(0.112, 0.054, 0.0)
	k.rod(peg, peg + Vector3(0.0, 0.085, 0.0), 0.013, 0.012, 8, WOOD)
	k.blob(peg + Vector3(0.0, 0.095, 0.0), Vector3(0.024, 0.021, 0.024), WOOD.lightened(0.1), 5, 9)


## The glass hopper. In the world it is real glass over the wheat; on the build menu a pale solid.
static func _hopper(k: MeshKit, solid: bool) -> void:
	var col := Color("e8f4f2") if solid else Color.WHITE
	BakeLooks._lathe(k, HOPPER_AT, [Vector2(0.035, 0.0), Vector2(0.05, 0.004), Vector2(0.09, 0.03), Vector2(0.118, 0.07),
		Vector2(0.126, 0.11), Vector2(0.124, 0.128)], col, 22)
	if solid:
		Homely._hoop(k, HOPPER_AT + Vector3.UP * 0.128, 0.124, 0.007, COPPER, Basis.IDENTITY, 22)


## The warm glass in the porthole: a coil you can see glowing while the motor runs.
static func _eye(k: MeshKit) -> void:
	k.blob(Vector3.ZERO, Vector3(0.034, 0.034, 0.012), MeshKit.glow(Color("ffcf8a"), 0.35), 5, 12)
	var last := Vector3(-0.022, 0, 0.012)
	for i in 12:
		var t := (i + 1) / 12.0
		var next := Vector3(-0.022 + t * 0.044, 0.01 * sin(t * TAU * 2.5), 0.013)
		k.rod(last, next, 0.0045, 0.0045, 5, MeshKit.glow(AMBER, 0.95))
		last = next


## Wheat in the hopper: a soft mound with grains on it. A scale fills the glass.
static func _wheat(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.03, 0), Vector3(0.1, 0.05, 0.1), BakeLooks.GRAIN.darkened(0.05), 5, 14)
	for i in 30:
		var a := i * 2.399
		var r := 0.088 * sqrt((i + 0.5) / 30.0)
		var y := 0.03 + 0.05 * sqrt(maxf(0.0, 1.0 - (r / 0.1) * (r / 0.1)))
		k.blob(Vector3(cos(a) * r, y, sin(a) * r), Vector3(0.011, 0.007, 0.015), BakeLooks.GRAIN.lightened(0.06 * (i % 3)), 3, 5)


# ---------------------------------------------------------------- in the world

static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._mesh(root, BakeLooks._cached("spark_mill_body", _body))
	base._block(body, Vector3(0, 0.17, 0), Vector3(0.54, 0.34, 0.40))
	KitchenLooks._pick(base, p, root, SparkMill.LANE, Vector3(0, 0.26, 0), Vector3(0.58, 0.52, 0.44))
	p.parts.stone = BakeLooks._moving(base, root, "spark_mill_stone", _stone.bind(Vector3.ZERO), STONE_AT)
	var wheat := base._mesh(root, BakeLooks._cached("spark_mill_wheat", _wheat))
	wheat.position = HOPPER_AT + Vector3.UP * 0.004
	p.parts.grains = wheat
	var glass := base._mesh(root, BakeLooks._cached("spark_mill_glass", _hopper.bind(false)), base._glass)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts.eye = BakeLooks._moving(base, root, "spark_mill_eye", _eye, EYE)
	var sack := base._mesh(root, BakeLooks._cached("mill_sack", BakeLooks._sack.bind(Vector3.ZERO, 1.0)))
	sack.position = SACK_AT
	p.parts.sack = sack
	var puff := BakeLooks._moving(base, root, "mill_puff", BakeLooks._flour_puff, SACK_AT + Vector3(0, 0.15, 0))
	puff.custom_aabb = AABB(Vector3(-0.2, -0.1, -0.2), Vector3(0.4, 0.4, 0.4))
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.parts.puff = puff
	# The same little bulb the workshop machines wear on a grid, sized for a table.
	PowerLooks.setup()
	var bulb := base._mesh(root, PowerLooks._bulb_mesh(), PowerLooks._parts)
	bulb.position = BULB
	bulb.scale = Vector3.ONE * 0.36
	bulb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bulb.set_instance_shader_parameter("spark_motion", Vector4(0, 0, 0, 6))
	bulb.visible = false
	p.parts.spark_bulb = bulb


static func dress(base: Base, p: Base.Piece) -> void:
	var m := BakeRules.mill(p)
	var motor: bool = m.get("motor", false)
	var start := float(m.get("motor_at", 0.0))
	var stop := start + 1.0e6 if motor else 0.0
	var stone: MeshInstance3D = p.parts.stone
	stone.set_instance_shader_parameter("bake_clock", Vector4(7, start, float(m.get("turned", 0.0)), stop))
	stone.set_instance_shader_parameter("bake_pose", Vector4(float(m.get("spin", 0.0)), float(m.get("spin_was", m.get("spin", 0.0))), 0, float(m.get("turn_at", -10.0))))
	var eye: MeshInstance3D = p.parts.eye
	eye.set_instance_shader_parameter("bake_clock", Vector4(8, start, 0, stop))
	var fill := float(m.get("wheat", 0)) / SparkMill.HOPPER
	var grains: MeshInstance3D = p.parts.grains
	grains.visible = fill > 0.0
	grains.scale = Vector3(0.55 + 0.62 * fill, 0.45 + 1.05 * fill, 0.55 + 0.62 * fill)
	fill = float(m.get("flour", 0)) / SparkMill.SACK
	var sack: MeshInstance3D = p.parts.sack
	sack.scale = Vector3(0.82 + 0.18 * fill, 0.42 + 0.58 * fill, 0.82 + 0.18 * fill)
	var puff_at := float(m.get("puff_at", -10.0))
	var puff: MeshInstance3D = p.parts.puff
	puff.set_instance_shader_parameter("bake_clock", Vector4(4, puff_at, 0, 0))
	if Clock.now - puff_at < 0.3 and p.parts.get("puffed", -10.0) != puff_at:
		p.parts.puffed = puff_at
		if BakeLooks._near_ear(base, p.pos):
			Sfx.play_at("pour", p.pos + SPOUT, -16.0, 1.4, 8.0)
	var grid: Power.Grid = base.power._grid_of.get(p.id)
	var bulb: MeshInstance3D = p.parts.spark_bulb
	bulb.visible = grid != null and PowerWords.supplied(grid)
	bulb.set_instance_shader_parameter("spark_look", Vector4(1.0 if motor else 0.0, 0, 0, 0))
