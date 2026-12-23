class_name ShipParts
extends RefCounted
## The little carved and painted things ShipLooks puts on a ship, and how they go on.

const WOOD := Color("c98f55")
const WOOD_DARK := Color("8a5a3c")
const INK := Color("3a2a26")
const SNOW := Color("fbf8f0")
const CREAM := Color("f6e6c4")
const BUTTER := Color("f4d27a")
const CORAL := Color("e8806e")
const ROSE := Color("f0a6b2")
const ORANGE := Color("e8925a")
const MOSS := Color("8fae5a")
const SKY := Color("8cbde0")
const HARBOUR := Color("4f86b0")
const GINGER := Color("e2a860")
const BRASS := Color("edbb75")
const COPPER := Color("c48551")
const GLASS := Color("c9ebe6")
const STRAW := Color("e8c983")
const NAVY := Color("3f5d86")
const GOLD := Color("ffdb8d")

## Where things sit on the Acorn.
const FIGURE_AT := Vector3(0, 0.56, -1.92)
const FIGURE_SIZE := 1.5
const BELL_AT := Vector3(0, 1.21, 1.99)
const BOXES_AT: Array[float] = [-0.62, 0.10]
const FLAG_AT := Vector3(0, 3.50, -0.80)
const BUNTING_END := Vector3(0, 1.30, 1.79)
## Where the periscope stands on the Walnut: behind the glass, clear of heads and of the name.
const SCOPE_AT := Vector3(-0.19, 0.24, 1.07)

static var _paint_materials := {}


## The hull's own material, so a pattern can be drawn on it.
static func paint_material(trim_above: float, around: bool) -> ShaderMaterial:
	var key := Vector2(trim_above, float(around))
	if not _paint_materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/ship_paint.gdshader")
		m.set_shader_parameter("trim_above", trim_above)
		m.set_shader_parameter("around", around)
		_paint_materials[key] = m
	return _paint_materials[key]


static func _flat(looks: Dictionary, part: String) -> int:
	return ShipLooks.pick_of(looks, part)


static func _keep(model: Dictionary, key: String, node: MeshInstance3D) -> void:
	if not model.has("dressed"):
		model["dressed"] = []
	model[key] = node
	model.dressed.append(node)


static func wear_acorn(model: Dictionary, looks: Dictionary) -> void:
	var body: Node3D = model.shell.get_parent()
	if not model.has("hulls"):
		model.shell.material_override = paint_material(99.0, false)
		var band: MeshInstance3D = model.paint[0]
		band.material_override = paint_material(-99.0, false)
		model["hulls"] = [model.shell, band]
	var cushion := ShipLooks.colour(_flat(looks, "cushions"), Color(0, 0, 0, 0))
	var lamp := _flat(looks, "lantern")
	model.fixed.mesh = AcornModel.fittings_mesh(cushion, lamp)
	model.wick.mesh = WalnutModel._make("acorn_wick" if lamp == 0 else "acorn_wick:%d" % lamp, func(k: MeshKit) -> void:
		if lamp == 0:
			k.blob(AcornModel.LAMP, Vector3(0.085, 0.10, 0.085), MeshKit.glow(WalnutModel.GOLD), 4, 8)
		else:
			lantern(k, AcornModel.LAMP, lamp, true))
	model.sail.mesh = AcornModel.sail_mesh(_flat(looks, "leaf"), _flat(looks, "leaf_tint"))
	var flag := [_flat(looks, "flag"), _flat(looks, "flag_main"), _flat(looks, "flag_trim"), _flat(looks, "bunting")]
	model.flag.mesh = WalnutModel._make("acorn_flag" if flag == [0, 0, 0, 0] else "acorn_flag:%d:%d:%d:%d" % flag, func(k: MeshKit) -> void:
		_flag(k, flag[0], ShipLooks.colour(flag[1], AcornModel.DOTS), ShipLooks.colour(flag[2], AcornModel.CREAM), flag[1] == 0 and flag[2] == 0, flag[3] > 0))
	var extras := [_flat(looks, "figure"), _flat(looks, "flowers"), _flat(looks, "bell")]
	if not model.has("extras"):
		_keep(model, "extras", WalnutModel.mesh(body, null))
		var bell := WalnutModel.mesh(body, WalnutModel._make("acorn_bell", _bell), Scenery.moving(Scenery.Motion.HANG, 0.0))
		bell.position = BELL_AT
		_keep(model, "bell", bell)
	var any: bool = extras != [0, 0, 0]
	model.extras.visible = any
	model.extras.mesh = WalnutModel._make("acorn_extras:%d:%d:%d" % extras, func(k: MeshKit) -> void: _acorn_extras(k, extras[0], extras[1] > 0, extras[2] > 0)) if any else null
	model.bell.visible = extras[2] > 0


static func wear_walnut(model: Dictionary, looks: Dictionary) -> void:
	var body: Node3D = model.shell.get_parent()
	if not model.has("hulls"):
		model.shell.material_override = paint_material(0.06, true)
		model["hulls"] = [model.shell]
	var nose_style := _flat(looks, "nose")
	model.fixed.mesh = WalnutModel.fittings_mesh(ShipLooks.colour(_flat(looks, "porthole"), WalnutModel.COPPER), nose_style)
	model.wick.mesh = WalnutModel._make("wick" if nose_style == 0 else "wick:%d" % nose_style, func(k: MeshKit) -> void:
		if nose_style == 0:
			k.blob(WalnutModel.LAMP, Vector3(0.091, 0.103, 0.091), MeshKit.glow(WalnutModel.GOLD), 4, 8)
		else:
			nose(k, WalnutModel.LAMP, nose_style, true))
	var fin_tone := ShipLooks.colour(_flat(looks, "fins"), WalnutModel.GREEN)
	for i in model.fins.size():
		var fin: MeshInstance3D = model.fins[i]
		fin.mesh = WalnutModel.fin_mesh(-1.0 if i % 2 == 0 else 1.0, fin_tone)
	var hat := _flat(looks, "periscope")
	if not model.has("extras"):
		_keep(model, "extras", WalnutModel.mesh(body, null))
	model.extras.visible = hat > 0
	model.extras.mesh = WalnutModel._make("walnut_scope:%d" % hat, func(k: MeshKit) -> void: _periscope(k, hat)) if hat > 0 else null


# The parts themselves

static func _acorn_extras(k: MeshKit, figure_kind: int, flowers: bool, bell: bool) -> void:
	if figure_kind > 0:
		figure(k, figure_kind, Transform3D(Basis.from_scale(Vector3.ONE * FIGURE_SIZE), FIGURE_AT), true)
	if flowers:
		_flower_boxes(k)
	if bell:
		# A little arm off the stem for the bell to hang from.
		var from := Vector3(0, 1.19, 1.86)
		k.rod(from, BELL_AT + Vector3(0, 0.01, 0), 0.022, 0.018, 6, AcornModel.TWIG)
		k.blob(BELL_AT + Vector3(0, 0.012, 0), Vector3.ONE * 0.026, BRASS, 4, 7)


static func _bell(k: MeshKit) -> void:
	k.rod(Vector3.ZERO, Vector3(0, -0.05, 0), 0.008, 0.008, 4, CREAM, false)
	k.rod(Vector3(0, -0.045, 0), Vector3(0, -0.07, 0), 0.022, 0.026, 8, BRASS)
	k.rod(Vector3(0, -0.07, 0), Vector3(0, -0.165, 0), 0.040, 0.066, 11, BRASS)
	k.rod(Vector3(0, -0.165, 0), Vector3(0, -0.182, 0), 0.074, 0.074, 11, BRASS.lightened(0.12))
	k.blob(Vector3(0, -0.196, 0), Vector3.ONE * 0.021, BRASS.darkened(0.25), 4, 7)
	k.rod(Vector3(0, -0.182, 0), Vector3(0, -0.24, 0), 0.006, 0.006, 4, CREAM, false)
	k.blob(Vector3(0, -0.25, 0), Vector3(0.016, 0.022, 0.016), AcornModel.DOTS, 4, 6)


static func _flower_boxes(k: MeshKit) -> void:
	var tones: Array[Color] = []
	for flower: String in Items.FLOWERS:
		tones.append(Items.LIST[flower].flower)
	var n := 0
	for side: float in [-1.0, 1.0]:
		for u: float in BOXES_AT:
			var rail := AcornModel._hull(u, 0.0, side)
			var at := rail + Vector3(side * 0.075, -0.04, 0)
			k.box(at, Vector3(0.11, 0.08, 0.32), Color("5f9d92"))
			k.box(at + Vector3(0, 0.042, 0), Vector3(0.125, 0.018, 0.335), Color("4a8077"))
			# A cushion of leaves, and flowers poking out of it.
			k.blob(at + Vector3(0, 0.06, 0), Vector3(0.06, 0.035, 0.16), MOSS, 3, 8)
			for f in 5:
				var z := -0.12 + f * 0.06
				var head := at + Vector3(side * 0.014 * (f % 2), 0.105 + 0.02 * ((f + n) % 3), z)
				var tone: Color = tones[(f + n * 2) % tones.size()]
				k.blob(head, Vector3(0.03, 0.016, 0.03), tone, 3, 6)
				k.blob(head + Vector3(0, 0.013, 0), Vector3.ONE * 0.01, BUTTER, 2, 4)
			n += 1


## A carved figure facing forward along -z, about 0.3 m tall, with the scroll that holds it to the bow.
static func figure(k: MeshKit, which: int, xf: Transform3D, bracket: bool) -> void:
	var b := func(at: Vector3, r: Vector3, tone: Color, rings := 5, sides := 9, under := Color(0, 0, 0, 0)) -> void:
		k.blob(xf * at, r * xf.basis.get_scale().x, tone, rings, sides, 0.0, null, under)
	var rod := func(from: Vector3, to: Vector3, r0: float, r1: float, tone: Color, sides := 6) -> void:
		var s := xf.basis.get_scale().x
		k.rod(xf * from, xf * to, r0 * s, r1 * s, sides, tone)
	var fin := func(p: Vector3, q: Vector3, r: Vector3, tone: Color) -> void:
		k.fin(xf * p, xf * q, xf * r, tone)
	if bracket:
		rod.call(Vector3(0, -0.04, 0.06), Vector3(0, -0.07, 0.15), 0.04, 0.03, WOOD_DARK, 7)
		b.call(Vector3(0, -0.075, 0.15), Vector3(0.045, 0.04, 0.04), WOOD_DARK.lightened(0.08), 4, 7)
		b.call(Vector3(0, -0.09, 0.07), Vector3(0.07, 0.03, 0.07), WOOD, 4, 8)
	match which:
		1:
			# A duck, sailing ahead of everyone.
			b.call(Vector3(0, -0.02, 0.02), Vector3(0.115, 0.095, 0.15), BUTTER, 6, 11, CREAM)
			for s: float in [-1.0, 1.0]:
				b.call(Vector3(s * 0.098, 0.0, 0.04), Vector3(0.035, 0.062, 0.10), BUTTER.darkened(0.07), 4, 8)
			b.call(Vector3(0, 0.055, 0.15), Vector3(0.045, 0.05, 0.05), BUTTER, 4, 7)
			b.call(Vector3(0, 0.115, -0.08), Vector3(0.085, 0.085, 0.085), BUTTER, 6, 11)
			b.call(Vector3(0, 0.095, -0.17), Vector3(0.05, 0.022, 0.055), ORANGE, 4, 8)
			for s: float in [-1.0, 1.0]:
				b.call(Vector3(s * 0.045, 0.14, -0.145), Vector3.ONE * 0.016, INK, 3, 6)
				b.call(Vector3(s * 0.05, 0.146, -0.157), Vector3.ONE * 0.005, SNOW, 2, 4)
				b.call(Vector3(s * 0.062, 0.095, -0.13), Vector3(0.02, 0.013, 0.012), ROSE, 3, 6)
		2:
			# A round fish, mouth open to the spray.
			b.call(Vector3.ZERO, Vector3(0.085, 0.12, 0.16), CORAL, 6, 11, CREAM)
			fin.call(Vector3(0, 0.0, 0.13), Vector3(0, 0.11, 0.25), Vector3(0, -0.01, 0.21), CORAL.darkened(0.08))
			fin.call(Vector3(0, 0.0, 0.13), Vector3(0, -0.11, 0.25), Vector3(0, 0.01, 0.21), CORAL.darkened(0.08))
			fin.call(Vector3(0, 0.10, -0.04), Vector3(0, 0.17, 0.05), Vector3(0, 0.10, 0.10), BUTTER)
			for s: float in [-1.0, 1.0]:
				fin.call(Vector3(s * 0.07, -0.03, 0.0), Vector3(s * 0.13, -0.07, 0.06), Vector3(s * 0.07, -0.06, 0.07), BUTTER)
				b.call(Vector3(s * 0.062, 0.035, -0.09), Vector3.ONE * 0.026, SNOW, 3, 7)
				b.call(Vector3(s * 0.074, 0.035, -0.105), Vector3.ONE * 0.014, INK, 3, 6)
				for n in 3:
					b.call(Vector3(s * 0.08, 0.02 - 0.04 * (n % 2), 0.0 + 0.045 * n), Vector3(0.012, 0.022, 0.022), CORAL.lightened(0.18), 3, 6)
			b.call(Vector3(0, -0.025, -0.158), Vector3(0.03, 0.026, 0.018), CORAL.darkened(0.3), 4, 7)
		3:
			# A puffy star with a sleepy smile.
			b.call(Vector3.ZERO, Vector3(0.085, 0.085, 0.06), BUTTER, 5, 10)
			for i in 5:
				var a := TAU * i / 5.0
				var tip := Vector3(sin(a), cos(a), 0) * 0.165
				rod.call(Vector3.ZERO, tip, 0.06, 0.022, BUTTER.lightened(0.04 * (i % 2)), 8)
				b.call(tip, Vector3.ONE * 0.024, BUTTER, 3, 7)
			for s: float in [-1.0, 1.0]:
				rod.call(Vector3(s * 0.045, 0.02, -0.062), Vector3(s * 0.015, 0.017, -0.064), 0.006, 0.006, INK, 4)
				b.call(Vector3(s * 0.05, -0.01, -0.058), Vector3(0.016, 0.01, 0.006), ROSE, 3, 6)
			rod.call(Vector3(-0.018, -0.022, -0.064), Vector3(0.0, -0.03, -0.066), 0.006, 0.006, INK, 4)
			rod.call(Vector3(0.0, -0.03, -0.066), Vector3(0.018, -0.022, -0.064), 0.006, 0.006, INK, 4)
		4:
			# A cat, curled up asleep with its tail round its nose.
			b.call(Vector3(0, -0.035, 0.03), Vector3(0.13, 0.085, 0.13), GINGER, 6, 11, CREAM)
			for n in 3:
				b.call(Vector3(0, 0.035, 0.06 + n * 0.035), Vector3(0.07 - n * 0.012, 0.022, 0.012), GINGER.darkened(0.18), 3, 7)
			b.call(Vector3(0, 0.0, -0.085), Vector3(0.085, 0.072, 0.075), GINGER, 6, 11, CREAM)
			for s: float in [-1.0, 1.0]:
				fin.call(Vector3(s * 0.025, 0.055, -0.09), Vector3(s * 0.07, 0.115, -0.08), Vector3(s * 0.078, 0.04, -0.075), GINGER.darkened(0.05))
				fin.call(Vector3(s * 0.04, 0.06, -0.098), Vector3(s * 0.066, 0.10, -0.092), Vector3(s * 0.07, 0.055, -0.092), ROSE)
				rod.call(Vector3(s * 0.05, 0.012, -0.152), Vector3(s * 0.018, 0.006, -0.158), 0.006, 0.006, INK, 4)
				b.call(Vector3(s * 0.058, -0.02, -0.14), Vector3(0.017, 0.011, 0.008), ROSE, 3, 6)
			b.call(Vector3(0, -0.012, -0.16), Vector3(0.012, 0.009, 0.008), ROSE.darkened(0.1), 3, 6)
			var last := Vector3(0.13, -0.08, 0.06)
			for i in range(1, 8):
				var a := -0.4 - i * 0.33
				var next := Vector3(cos(a) * 0.14, -0.085, sin(a) * 0.13 - 0.02)
				rod.call(last, next, 0.03, 0.03, GINGER if i < 6 else CREAM, 6)
				last = next
			b.call(last, Vector3.ONE * 0.03, CREAM, 4, 7)
		5:
			# A frog, smiling at the sea.
			b.call(Vector3(0, -0.02, 0), Vector3(0.14, 0.08, 0.12), MOSS, 6, 12, Color("e2eda8"))
			for s: float in [-1.0, 1.0]:
				b.call(Vector3(s * 0.062, 0.06, -0.05), Vector3.ONE * 0.046, MOSS, 5, 9)
				b.call(Vector3(s * 0.064, 0.068, -0.082), Vector3.ONE * 0.026, SNOW, 4, 7)
				b.call(Vector3(s * 0.064, 0.07, -0.103), Vector3.ONE * 0.013, INK, 3, 6)
				b.call(Vector3(s * 0.088, -0.005, -0.092), Vector3(0.02, 0.013, 0.01), ROSE, 3, 6)
				b.call(Vector3(s * 0.075, -0.09, -0.085), Vector3(0.045, 0.02, 0.04), MOSS.lightened(0.12), 4, 7)
				b.call(Vector3(s * 0.12, -0.08, 0.05), Vector3(0.04, 0.025, 0.06), MOSS.darkened(0.08), 4, 7)
			var mouth := [Vector3(-0.07, 0.0, -0.105), Vector3(-0.035, -0.018, -0.118), Vector3(0.0, -0.022, -0.121), Vector3(0.035, -0.018, -0.118), Vector3(0.07, 0.0, -0.105)]
			for i in mouth.size() - 1:
				rod.call(mouth[i], mouth[i + 1], 0.006, 0.006, INK, 4)
			for n in 3:
				b.call(Vector3(-0.05 + n * 0.05, 0.05, 0.03 + 0.02 * (n % 2)), Vector3(0.018, 0.008, 0.018), MOSS.darkened(0.2), 3, 6)
		6:
			# A little bird carrying a lantern in its beak. The lantern always glows a little.
			b.call(Vector3(0, -0.01, 0.03), Vector3(0.095, 0.10, 0.12), SKY, 6, 11, CREAM)
			b.call(Vector3(0, 0.10, -0.055), Vector3.ONE * 0.07, SKY, 5, 10)
			for s: float in [-1.0, 1.0]:
				b.call(Vector3(s * 0.085, 0.0, 0.045), Vector3(0.03, 0.06, 0.09), HARBOUR, 4, 8)
				b.call(Vector3(s * 0.036, 0.122, -0.108), Vector3.ONE * 0.013, INK, 3, 6)
				b.call(Vector3(s * 0.048, 0.09, -0.105), Vector3(0.015, 0.01, 0.008), ROSE, 3, 6)
			fin.call(Vector3(0, 0.03, 0.13), Vector3(0.05, 0.10, 0.23), Vector3(-0.05, 0.10, 0.23), HARBOUR)
			b.call(Vector3(0, 0.17, -0.06), Vector3(0.012, 0.03, 0.02), HARBOUR, 3, 6)
			rod.call(Vector3(0, 0.095, -0.115), Vector3(0, 0.085, -0.165), 0.02, 0.004, ORANGE, 6)
			var lamp := Vector3(0, -0.02, -0.18)
			rod.call(Vector3(0, 0.08, -0.16), lamp + Vector3(0, 0.05, 0), 0.004, 0.004, INK, 4)
			for s: float in [-1.0, 1.0]:
				rod.call(lamp + Vector3(0, s * 0.04, 0), lamp + Vector3(0, s * 0.052, 0), 0.032, 0.022, BRASS, 8)
			b.call(lamp, Vector3(0.026, 0.036, 0.026), MeshKit.glow(GOLD, 0.8), 4, 8)


static func _flag(k: MeshKit, design: int, main: Color, second: Color, own_colours: bool, bunting: bool) -> void:
	k.parts = true
	k.part = -1.0
	k.rod(Vector3.ZERO, Vector3(0, 0.34, 0), 0.014, 0.010, 5, AcornModel.TWIG)
	if design == 0 and own_colours:
		# The pennant it's built with.
		for s: float in [-1.0, 1.0]:
			k.cloth(Vector3(0, 0.33, 0), Vector3(0.33, 0.25, 0.02 * s), Vector3(0, 0.17, 0), Vector3(0.0, 0.03, 0.20 * s), 2.0 + s * 0.2, AcornModel.DOTS)
	else:
		var top := 0.33
		var low := 0.17
		match design:
			0:
				_sheet(k, [Vector2(0, top), Vector2(0.34, 0.25), Vector2(0, low)], 0.0, main)
				_sheet(k, [Vector2(0.0, 0.29), Vector2(0.18, 0.25), Vector2(0.0, 0.21)], 1.0, second)
			1:
				_sheet(k, [Vector2(0, top), Vector2(0.31, top), Vector2(0.21, 0.25), Vector2(0.31, low), Vector2(0, low)], 0.0, main)
				_sheet(k, [Vector2(0, 0.265), Vector2(0.235, 0.265), Vector2(0.235, 0.235), Vector2(0, 0.235)], 1.0, second)
			2:
				_sheet(k, [Vector2(0, top), Vector2(0.30, top), Vector2(0.30, low), Vector2(0, low)], 0.0, main)
				_sheet(k, [Vector2(0, 0.275), Vector2(0.30, 0.275), Vector2(0.30, 0.225), Vector2(0, 0.225)], 1.0, second)
			3, 4, 5:
				_sheet(k, [Vector2(0, top), Vector2(0.30, top), Vector2(0.30, low), Vector2(0, low)], 0.0, main)
				var mid := Vector2(0.155, 0.25)
				var ring: Array[Vector2] = []
				for i in 14:
					var a := TAU * i / 14.0
					var r := 0.048
					if design == 4:
						r = 0.062 * (0.48 + 0.52 * pow(absf(cos(a * 2.5)), 1.6))
					ring.append(mid + Vector2(sin(a), cos(a)) * r * (Vector2(1.35, 1.0) if design == 5 else Vector2.ONE))
				_sheet(k, ring, 1.0, second)
				if design == 5:
					_sheet(k, [mid + Vector2(0.05, 0), mid + Vector2(0.105, 0.035), mid + Vector2(0.105, -0.035)], 1.0, second)
					_sheet(k, [mid + Vector2(-0.032, 0.012), mid + Vector2(-0.02, 0.012), mid + Vector2(-0.026, 0.02)], 2.0, main)
	if bunting:
		_bunting(k, main, second)
	k.part = 0.0


## A flat piece of flag. Layer 0 is the cloth; higher layers lie a hair in front, on both faces.
static func _sheet(k: MeshKit, outline: Array, layer: float, tone: Color) -> void:
	var middle := Vector2.ZERO
	for p: Vector2 in outline:
		middle += p
	middle /= outline.size()
	k.part = 2.0
	for face: float in [-1.0, 1.0]:
		var lift := 0.0045 * layer * face
		for i in outline.size():
			var a: Vector2 = outline[i]
			var b: Vector2 = outline[(i + 1) % outline.size()]
			var points: Array[Vector3] = [Vector3(middle.x, middle.y, lift), Vector3(a.x, a.y, lift), Vector3(b.x, b.y, lift)]
			var moves: Array[Vector3] = []
			for p: Vector3 in points:
				moves.append(p + Vector3(0, 0.035, 0.19) * pow(clampf(p.x / 0.31, 0.0, 1.0), 1.4))
			if (points[2] - points[0]).cross(points[1] - points[0]).z * face < 0.0:
				k.tri_to(points[0], points[2], points[1], moves[0], moves[2], moves[1], tone if face > 0.0 else tone.darkened(0.1))
			else:
				k.tri_to(points[0], points[1], points[2], moves[0], moves[1], moves[2], tone if face > 0.0 else tone.darkened(0.1))


## Little flags on a line from the mast top back to the stem.
static func _bunting(k: MeshKit, main: Color, second: Color) -> void:
	var from := Vector3(0, -0.03, 0)
	var to := BUNTING_END - FLAG_AT
	var line := func(s: float) -> Vector3: return from.lerp(to, s) - Vector3(0, 0.13 * sin(PI * s), 0)
	k.part = -1.0
	for i in 14:
		k.rod(line.call(i / 14.0), line.call((i + 1) / 14.0), 0.006, 0.006, 4, CREAM, false)
	var tones: Array[Color] = [main, second, Color("5f9d92"), BUTTER]
	for i in 9:
		var s := 0.08 + i * 0.105
		var a: Vector3 = line.call(s - 0.028)
		var b: Vector3 = line.call(s + 0.028)
		var tip: Vector3 = (a + b) * 0.5 - Vector3(0, 0.11, 0)
		k.part = 1.0 + i * 0.73
		var tone: Color = tones[i % tones.size()]
		k.tri_to(a, b, tip, a, b, tip + Vector3(0.07, 0.01, 0), tone)
		k.tri_to(a, tip, b, a, tip + Vector3(0.07, 0.01, 0), b, tone.darkened(0.1))


## The Acorn's lantern in another style. Glowing is the lit one the ship shows at night.
static func lantern(k: MeshKit, at: Vector3, style: int, glowing: bool) -> void:
	var grow := 1.06 if glowing else 1.0
	match style:
		1:
			# Paper, round and red, with a tassel.
			var paper := MeshKit.glow(Color("ffb27a"), 0.75) if glowing else Color("d65f4f")
			k.blob(at, Vector3(0.10, 0.11, 0.10) * grow, paper, 6, 11)
			if not glowing:
				for y: float in [-0.055, 0.0, 0.055]:
					var r := 0.10 * sqrt(1.0 - pow(y / 0.11, 2.0)) + 0.004
					k.rod(at + Vector3(0, y - 0.004, 0), at + Vector3(0, y + 0.004, 0), r, r, 11, Color("b4483c"))
				for s: float in [-1.0, 1.0]:
					k.rod(at + Vector3.UP * s * 0.095, at + Vector3.UP * s * 0.125, 0.045, 0.04, 8, AcornModel.TWIG)
				k.rod(at - Vector3.UP * 0.125, at - Vector3.UP * 0.19, 0.008, 0.008, 4, BUTTER, false)
				k.blob(at - Vector3.UP * 0.20, Vector3(0.016, 0.026, 0.016), BUTTER, 4, 6)
		2:
			# A glass globe with a brass cap.
			var glass := MeshKit.glow(GOLD, 0.85) if glowing else GLASS
			k.blob(at, Vector3(0.088, 0.09, 0.088) * grow, glass, 6, 11)
			if not glowing:
				k.rod(at + Vector3.UP * 0.07, at + Vector3.UP * 0.13, 0.055, 0.025, 9, BRASS)
				k.rod(at - Vector3.UP * 0.085, at - Vector3.UP * 0.105, 0.05, 0.03, 9, BRASS)
				k.blob(at + Vector3(0.035, 0.035, -0.06), Vector3(0.014, 0.022, 0.01), SNOW, 3, 5)
		3:
			_star_lamp(k, at, glowing, BUTTER)


## The Walnut's nose light in another style.
static func nose(k: MeshKit, at: Vector3, style: int, glowing: bool) -> void:
	var grow := 1.06 if glowing else 1.0
	match style:
		1:
			# A round bulb in a copper ring.
			k.blob(at, Vector3(0.082, 0.09, 0.082) * grow, MeshKit.glow(GOLD, 0.85) if glowing else GLASS, 6, 11)
			if not glowing:
				for i in 12:
					var a := TAU * i / 12.0
					var b := TAU * (i + 1) / 12.0
					k.rod(at + Vector3(cos(a), 0, sin(a)) * 0.086, at + Vector3(cos(b), 0, sin(b)) * 0.086, 0.012, 0.012, 5, COPPER, false)
				k.rod(at + Vector3.UP * 0.075, at + Vector3.UP * 0.13, 0.04, 0.022, 8, COPPER)
				k.blob(at + Vector3(0.03, 0.035, -0.06), Vector3(0.013, 0.02, 0.01), SNOW, 3, 5)
		2:
			_star_lamp(k, at, glowing, BUTTER)
		3:
			# A fish lamp, nose first.
			var body := MeshKit.glow(Color("ffc39a"), 0.8) if glowing else CORAL
			k.blob(at, Vector3(0.065, 0.08, 0.11) * grow, body, 6, 11, 0.0, null, Color(0, 0, 0, 0) if glowing else CREAM)
			if not glowing:
				k.fin(at + Vector3(0, 0, 0.09), at + Vector3(0, 0.08, 0.18), at + Vector3(0, -0.08, 0.18), CORAL.darkened(0.1))
				k.fin(at + Vector3(0, 0.07, -0.02), at + Vector3(0, 0.12, 0.04), at + Vector3(0, 0.075, 0.07), BUTTER)
				for s: float in [-1.0, 1.0]:
					k.blob(at + Vector3(s * 0.05, 0.025, -0.065), Vector3.ONE * 0.016, INK, 3, 6)
				k.rod(at + Vector3.UP * 0.075, at + Vector3.UP * 0.13, 0.02, 0.016, 6, COPPER)


## A paper star with points all round.
static func _star_lamp(k: MeshKit, at: Vector3, glowing: bool, tone: Color) -> void:
	var paper := MeshKit.glow(GOLD, 0.8) if glowing else tone
	var grow := 1.07 if glowing else 1.0
	k.blob(at, Vector3.ONE * 0.055 * grow, paper, 5, 9)
	for i in 10:
		var y := 1.0 - (i + 0.5) / 10.0 * 2.0
		var r := sqrt(1.0 - y * y)
		var a := i * 2.39996
		var out := Vector3(cos(a) * r, y * 0.85, sin(a) * r).normalized()
		k.rod(at + out * 0.03, at + out * 0.115 * grow, 0.034 * grow, 0.006, 6, paper)
	if not glowing:
		k.rod(at + Vector3.UP * 0.06, at + Vector3.UP * 0.13, 0.012, 0.012, 5, BRASS)


static func _periscope(k: MeshKit, hat: int, foot := SCOPE_AT, tall := 1.22) -> void:
	var top := foot + Vector3(0, tall, 0)
	k.rod(foot, top, 0.042, 0.04, 8, COPPER)
	for n in 4:
		var y := tall - 1.0 + n * 0.3
		if y > 0.02:
			k.rod(foot + Vector3(0, y, 0), foot + Vector3(0, y + 0.035, 0), 0.05, 0.05, 8, BRASS)
	# The head looks ahead.
	var head := top + Vector3(0, 0.04, 0)
	k.blob(head, Vector3(0.06, 0.06, 0.07), COPPER, 5, 9)
	k.rod(head, head + Vector3(0, 0, -0.13), 0.052, 0.05, 9, COPPER)
	k.rod(head + Vector3(0, 0, -0.13), head + Vector3(0, 0, -0.15), 0.06, 0.06, 9, BRASS)
	k.rod(head + Vector3(0, 0, -0.15), head + Vector3(0, 0, -0.153), 0.045, 0.045, 9, GLASS)
	k.blob(head + Vector3(0.015, 0.015, -0.156), Vector3(0.012, 0.012, 0.004), SNOW, 3, 5)
	var crown := head + Vector3(0, 0.055, -0.01)
	match hat:
		1:
			# A knitted bobble hat with a cream stripe.
			k.blob(crown + Vector3(0, 0.02, 0), Vector3(0.072, 0.07, 0.072), Color("d65f4f"), 5, 10)
			k.rod(crown - Vector3(0, 0.02, 0), crown + Vector3(0, 0.012, 0), 0.077, 0.077, 10, CREAM)
			k.blob(crown + Vector3(0, 0.1, 0), Vector3.ONE * 0.032, CREAM, 4, 8)
		2:
			# A straw sun hat with a ribbon and a flower.
			k.rod(crown - Vector3(0, 0.01, 0), crown, 0.14, 0.14, 14, STRAW)
			k.rod(crown, crown + Vector3(0, 0.07, 0), 0.066, 0.058, 11, STRAW.lightened(0.05))
			k.rod(crown + Vector3(0, 0.005, 0), crown + Vector3(0, 0.025, 0), 0.069, 0.067, 11, CORAL)
			k.blob(crown + Vector3(0.06, 0.02, -0.03), Vector3.ONE * 0.02, SNOW, 3, 6)
			k.blob(crown + Vector3(0.068, 0.022, -0.034), Vector3.ONE * 0.009, BUTTER, 3, 5)
		3:
			# A sailor's cap.
			k.rod(crown - Vector3(0, 0.01, 0), crown + Vector3(0, 0.05, 0), 0.068, 0.078, 11, SNOW)
			k.rod(crown - Vector3(0, 0.012, 0), crown + Vector3(0, 0.012, 0), 0.07, 0.07, 11, NAVY)
			k.blob(crown + Vector3(0, -0.005, -0.075), Vector3(0.058, 0.011, 0.038), NAVY.darkened(0.2), 4, 8)
			k.blob(crown + Vector3(0, 0.053, 0), Vector3(0.022, 0.009, 0.022), NAVY, 3, 6)
		4:
			# A ring of flowers.
			var tones: Array[Color] = [Color("e2483a"), SNOW, Color("f58fb0"), BUTTER, Color("5f8fe0"), Color("a07fd8"), Color("ee9e82")]
			for i in 7:
				var a := TAU * i / 7.0
				var at := crown + Vector3(cos(a) * 0.062, 0.012, sin(a) * 0.062)
				k.blob(at + Vector3(cos(a + 0.45) * 0.03, -0.006, sin(a + 0.45) * 0.03), Vector3(0.022, 0.009, 0.012), MOSS, 3, 6)
				k.blob(at, Vector3(0.026, 0.02, 0.026), tones[i], 4, 7)
				k.blob(at + Vector3(0, 0.017, 0), Vector3.ONE * 0.009, BUTTER if i != 3 else CORAL, 3, 5)


## The item: a little pot of paint with a dribble down its side.
static func paint_pot(k: MeshKit) -> void:
	k.rod(Vector3(0, -0.40, 0), Vector3(0, 0.14, 0), 0.30, 0.32, 12, Color("d8dde2"))
	k.rod(Vector3(0, -0.20, 0), Vector3(0, -0.02, 0), 0.315, 0.33, 12, Color("5f9d92"))
	k.rod(Vector3(0, 0.12, 0), Vector3(0, 0.17, 0), 0.335, 0.335, 12, Color("b8c0c8"))
	k.blob(Vector3(0, 0.16, 0), Vector3(0.29, 0.05, 0.29), CORAL, 4, 12)
	for i in 4:
		var a := 0.5 + i * 0.32
		var at := Vector3(cos(a) * 0.33, 0.12 - 0.09 * (i % 2) - 0.04 * i, sin(a) * 0.33)
		k.rod(Vector3(cos(a) * 0.33, 0.16, sin(a) * 0.33), at, 0.045, 0.04, 6, CORAL)
		k.blob(at, Vector3.ONE * 0.05, CORAL, 4, 6)
	k.rod(Vector3(-0.1, 0.12, 0.05), Vector3(0.24, 0.62, -0.10), 0.035, 0.03, 6, WOOD)
	k.blob(Vector3(-0.12, 0.10, 0.06), Vector3(0.07, 0.06, 0.07), CORAL.darkened(0.1), 4, 7)
