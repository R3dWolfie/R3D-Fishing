class_name TractorModel
extends RefCounted
## The tractor: a round coral hood with two lamps for eyes, big soft wheels, a striped parasol and a jar of sparks
## on its nose that says how much is left. Its nose points to -Z. Behind it a wooden trailer with a bench for two.

const SEATS := [Vector3(0, 0.66, 0.46), Vector3(-0.37, 0.50, -0.50), Vector3(0.37, 0.50, -0.50)]      # the last two from the middle of the trailer
const LAMP := Vector3(0, 0.98, -1.30)
const HITCH := Vector3(0, 0.46, 1.16)
const AXLE := 1.95                       # from the hitch to the trailer's wheels
const BIG := 0.52
const SMALL := 0.35
const CART := 0.37
const WHEELS := [Vector3(-0.66, BIG, 0.52), Vector3(0.66, BIG, 0.52), Vector3(-0.55, SMALL, -0.78), Vector3(0.55, SMALL, -0.78)]
const JAR := Vector3(0, 1.26, -0.72)
const TOOL_AT := Vector3(0, 0.0, -1.62)
const LOAD := 10                         # things one can see lying in the trailer


static func dress(root: Node3D) -> Dictionary:
	var out := {}
	out["body"] = _part(root, "tractor_body", body)
	out["shade"] = _part(root, "tractor_shade", parasol)
	out.shade.position = Vector3(0, 2.36, 0.98)
	out["wheels"] = []
	for i in 4:
		var w := _part(root, "tractor_wheel_big" if i < 2 else "tractor_wheel_small", wheel.bind(BIG if i < 2 else SMALL, 0.30 if i < 2 else 0.22))
		w.position = WHEELS[i]
		out.wheels.append(w)
	out["helm"] = _part(root, "tractor_helm", helm)
	out.helm.transform = Transform3D(Basis(Vector3.RIGHT, 0.62), Vector3(0, 1.36, -0.06))
	out["wick"] = _part(root, "tractor_eyes", eyes)
	out["sparks"] = _part(root, "tractor_sparks", sparks)
	out.sparks.position = JAR + Vector3.DOWN * 0.13
	var glass := _part(root, "tractor_glass", jar)
	glass.position = JAR
	glass.material_override = LivelyLooks.glass()
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	out["tools"] = []
	for i in 4:
		var t := Node3D.new()
		t.position = TOOL_AT
		root.add_child(t)
		_part(t, "tractor_tool%d" % i, [plough, seeder, sprayer, picker][i])
		out.tools.append(t)
	out["reel"] = _part(out.tools[3], "tractor_reel", reel)
	out.reel.position = Vector3(0, 0.42, -0.10)
	out["drum"] = _part(out.tools[1], "tractor_drum", drum)
	out.drum.position = Vector3(0, 0.25, -0.08)
	return out


static func trailer(root: Node3D) -> Dictionary:
	var out := {"root": root}
	_part(root, "trailer_body", cart)
	out["wheels"] = []
	for s: float in [-1.0, 1.0]:
		var w := _part(root, "trailer_wheel", wheel.bind(CART, 0.20))
		w.position = Vector3(s * 0.80, CART, 0.10)
		out.wheels.append(w)
	out["load"] = Node3D.new()
	root.add_child(out.load)
	return out


static func _part(root: Node3D, key: String, build_it: Callable) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = FieldLooks.cached(key, build_it)
	mi.material_override = Scenery.material()
	mi.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	Settings.draw_until(mi, 190.0)
	root.add_child(mi)
	return mi


# ------------------------------------------------------------------ its body

static func body(k: MeshKit) -> void:
	var s := Soft.new()
	# The hood, rounder in front.
	s.ball(Vector3(0, 0.90, -0.62), Vector3(0.43, 0.35, 0.70), FieldLooks.CORAL, Basis.IDENTITY, 12)
	s.ball(Vector3(0, 0.84, -0.95), Vector3(0.40, 0.33, 0.37), FieldLooks.CORAL, Basis.IDENTITY, 12)
	s.ball(Vector3(0, 0.80, -1.13), Vector3(0.33, 0.25, 0.215), FieldLooks.CREAM, Basis.IDENTITY, 12)
	# Grille: three soft bars like a smile.
	for i in 3:
		s.limb(Vector3(-0.15 + 0.02 * i, 0.77 - 0.065 * i, -1.335 + 0.012 * i), Vector3(0.15 - 0.02 * i, 0.77 - 0.065 * i, -1.335 + 0.012 * i), 0.017, 0.017, FieldLooks.BARK, true, 8)
	# A cream line along each side.
	for side: float in [-1.0, 1.0]:
		s.chain([Vector3(side * 0.37, 0.97, -1.05), Vector3(side * 0.425, 0.98, -0.72), Vector3(side * 0.40, 0.98, -0.32)], [0.022, 0.026, 0.022], func(_n: int) -> Color: return FieldLooks.CREAM)
		# Fenders over the big wheels, a lamp on each.
		s.ball(Vector3(side * 0.64, 1.00, 0.50), Vector3(0.20, 0.19, 0.54), FieldLooks.CORAL, Basis.IDENTITY, 10)
		s.limb(Vector3(side * 0.64, 1.165, 0.22), Vector3(side * 0.64, 1.165, 0.78), 0.032, 0.032, FieldLooks.CREAM, true, 8)
		s.ball(Vector3(side * 0.66, 0.98, 1.00), Vector3(0.055, 0.055, 0.035), MeshKit.glow(Color("ff8f6b"), 0.45), Basis.IDENTITY, 6)
		# Steps to climb up.
		s.box(Vector3(side * 0.50, 0.46, -0.14), Vector3(0.26, 0.045, 0.30), FieldLooks.WOOD)
		s.limb(Vector3(side * 0.44, 0.46, -0.14), Vector3(side * 0.34, 0.66, -0.14), 0.025, 0.025, FieldLooks.BARK, true, 6)
	# Under the seat, and the axles.
	s.ball(Vector3(0, 0.76, 0.48), Vector3(0.46, 0.28, 0.60), FieldLooks.CORAL.darkened(0.06), Basis.IDENTITY, 10)
	s.ball(Vector3(0, 0.58, -0.10), Vector3(0.30, 0.19, 1.02), FieldLooks.BARK, Basis.IDENTITY, 9)
	s.limb(Vector3(-0.60, BIG, 0.52), Vector3(0.60, BIG, 0.52), 0.07, 0.07, FieldLooks.BARK, true, 8)
	s.limb(Vector3(-0.50, SMALL + 0.06, -0.78), Vector3(0.50, SMALL + 0.06, -0.78), 0.055, 0.055, FieldLooks.BARK, true, 8)
	# A fat seat with a back.
	s.ball(Vector3(0, 1.045, 0.46), Vector3(0.335, 0.085, 0.30), FieldLooks.MINT, Basis.IDENTITY, 9)
	s.ball(Vector3(0, 1.25, 0.90), Vector3(0.30, 0.24, 0.080), FieldLooks.MINT, Basis(Vector3.RIGHT, 0.14), 9)
	for i in 3:
		s.ball(Vector3(-0.12 + 0.12 * i, 1.27, 0.818), Vector3(0.018, 0.018, 0.012), FieldLooks.CREAM, Basis.IDENTITY, 5)
	# The column of the wheel, and a dial beside it.
	s.limb(Vector3(0, 1.02, -0.20), Vector3(0, 1.34, -0.08), 0.045, 0.034, FieldLooks.BARK, true, 8)
	s.ball(Vector3(0.21, 1.15, -0.17), Vector3(0.07, 0.07, 0.03), FieldLooks.BRASS, Basis(Vector3.RIGHT, -0.5), 8)
	s.ball(Vector3(0.21, 1.165, -0.145), Vector3(0.055, 0.055, 0.02), FieldLooks.CREAM, Basis(Vector3.RIGHT, -0.5), 8)
	# Where the jar stands, a tuft of leaves beside it, and the pole of the parasol.
	s.limb(JAR + Vector3.DOWN * 0.19, JAR + Vector3.DOWN * 0.12, 0.155, 0.145, FieldLooks.BRASS, true, 14)
	s.limb(JAR + Vector3.UP * 0.155, JAR + Vector3.UP * 0.20, 0.10, 0.085, FieldLooks.BRASS, true, 12)
	s.limb(Vector3(0, 0.95, 1.02), Vector3(0, 2.44, 1.00), 0.032, 0.026, FieldLooks.HONEY, true, 8)
	s.ball(Vector3(0, 0.95, 1.02), Vector3(0.07, 0.06, 0.07), FieldLooks.BRASS, Basis.IDENTITY, 7)
	# The hook behind.
	s.limb(Vector3(0, 0.52, 0.90), HITCH, 0.05, 0.045, FieldLooks.BARK, true, 8)
	s.ball(HITCH, Vector3.ONE * 0.075, FieldLooks.BRASS, Basis.IDENTITY, 8)
	# Arms that carry the tool.
	for side: float in [-1.0, 1.0]:
		s.chain([Vector3(side * 0.27, 0.56, -0.90), Vector3(side * 0.30, 0.50, -1.25), TOOL_AT + Vector3(side * 0.30, 0.42, 0.06)], [0.045, 0.040, 0.035], func(_n: int) -> Color: return FieldLooks.BRASS)
	DeepLooks.join(k, s)


static func eyes(k: MeshKit) -> void:
	var s := Soft.new()
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * 0.20, 0.95, -1.225), Vector3(0.105, 0.105, 0.06), FieldLooks.BRASS, Basis(Vector3.UP, side * -0.28), 9)
		s.ball(Vector3(side * 0.205, 0.95, -1.262), Vector3(0.083, 0.083, 0.045), MeshKit.glow(Color("fff0c0"), 0.30), Basis(Vector3.UP, side * -0.28), 9)
		s.ball(Vector3(side * 0.200, 0.945, -1.300), Vector3(0.036, 0.046, 0.016), FieldLooks.INK, Basis(Vector3.UP, side * -0.28), 8)
		s.ball(Vector3(side * 0.200 + 0.014, 0.965, -1.313), Vector3(0.011, 0.013, 0.006), Color.WHITE, Basis(Vector3.UP, side * -0.28), 5)
	DeepLooks.join(k, s)


static func helm(k: MeshKit) -> void:
	k.hoop(Vector3.ZERO, 0.185, 0.026, FieldLooks.INK, Basis.IDENTITY, 26, 9)
	for i in 3:
		k.rod(Vector3.ZERO, Vector3(sin(TAU * i / 3.0), 0, cos(TAU * i / 3.0)) * 0.175, 0.014, 0.014, 7, FieldLooks.HONEY)
	k.blob(Vector3(0, 0.01, 0), Vector3(0.045, 0.030, 0.045), FieldLooks.BRASS, 6, 12)


static func jar(k: MeshKit) -> void:
	KitchenLooks.profile(k, Vector3.ZERO, [Vector2(0.0, -0.135), Vector2(0.105, -0.13), Vector2(0.135, -0.09), Vector2(0.140, 0.03), Vector2(0.115, 0.115), Vector2(0.085, 0.155)], Color.WHITE, 1.0, 22)


## What's in the jar. It stands on its foot, so scaled up and down it's a level.
static func sparks(k: MeshKit) -> void:
	k.blob(Vector3(0, 0.12, 0), Vector3(0.108, 0.125, 0.108), MeshKit.glow(Color("ffd873"), 0.85), 7, 16)


## Turns round X.
static func wheel(k: MeshKit, r: float, wide: float) -> void:
	var s := Soft.new()
	var flat := Basis(Vector3.BACK, PI * 0.5)
	var thick := wide * 0.5
	s.ring(Vector3.ZERO, Vector2(r - thick, r - thick), thick, FieldLooks.RUBBER, flat, 1.0)
	s.ball(Vector3.ZERO, Vector3(r - thick * 0.9, wide * 0.30, r - thick * 0.9), FieldLooks.HONEY, flat, 9)
	for side: float in [-1.0, 1.0]:
		s.ball(Vector3(side * wide * 0.30, 0, 0), Vector3(0.045, r * 0.24, r * 0.24), FieldLooks.CREAM, Basis.IDENTITY, 8)
		s.ball(Vector3(side * wide * 0.43, 0, 0), Vector3(0.030, r * 0.10, r * 0.10), FieldLooks.BRASS, Basis.IDENTITY, 7)
		for i in 5:
			var a := TAU * i / 5.0
			s.ball(Vector3(side * wide * 0.27, cos(a) * r * 0.42, sin(a) * r * 0.42), Vector3(0.022, r * 0.07, r * 0.07), FieldLooks.BARK, Basis.IDENTITY, 5)
	DeepLooks.join(k, s)
	# Soft treads, slanted one way and the other.
	var n := 14 if r > 0.45 else 11
	for i in n:
		var a := TAU * i / n
		for side: float in [-1.0, 1.0]:
			var out := Vector3(0, cos(a + side * 0.10), sin(a + side * 0.10))
			Homely._soft(k, out * (r - 0.012) + Vector3(side * wide * 0.20, 0, 0), Vector3(wide * 0.42, 0.055, 0.075), 0.02, FieldLooks.RUBBER.lightened(0.05), Basis(Vector3.RIGHT, a + side * 0.10) * Basis(Vector3.UP, side * 0.45))


## A small striped parasol with a scalloped edge.
static func parasol(k: MeshKit) -> void:
	var sides := 32
	var rows := [Vector2(0.80, -0.04), Vector2(0.72, 0.075), Vector2(0.50, 0.185), Vector2(0.25, 0.25), Vector2(0.0, 0.275)]
	for i in sides:
		var c := FieldLooks.CREAM if (i / 4) % 2 else FieldLooks.MINT
		for j in rows.size() - 1:
			var quad: Array[Vector3] = []
			for at: Array in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a: float = TAU * at[0] / sides
				quad.append(Vector3(cos(a) * rows[at[1]].x, rows[at[1]].y, sin(a) * rows[at[1]].x))
			k.quad_out(quad[0], quad[1], quad[2], quad[3], c, Vector3(0, -0.6, 0))
			k.quad_out(quad[0] - Vector3.UP * 0.012, quad[1] - Vector3.UP * 0.012, quad[2] - Vector3.UP * 0.012, quad[3] - Vector3.UP * 0.012, c.darkened(0.12), Vector3(0, 3.0, 0))
		if i % 4 == 1:
			var a := TAU * (i + 1.0) / sides
			k.blob(Vector3(cos(a) * 0.785, -0.045, sin(a) * 0.785), Vector3(0.045, 0.045, 0.14), c, 5, 10)
	k.blob(Vector3(0, 0.30, 0), Vector3(0.045, 0.05, 0.045), FieldLooks.BRASS, 6, 10)


# ------------------------------------------------------------------ what it carries in front

static func _bar(k: MeshKit, high := 0.42) -> void:
	k.rod(Vector3(-0.88, high, 0), Vector3(0.88, high, 0), 0.040, 0.040, 10, FieldLooks.MINT)
	for side: float in [-1.0, 1.0]:
		k.blob(Vector3(side * 0.89, high, 0), Vector3.ONE * 0.058, FieldLooks.BRASS, 6, 10)


static func plough(k: MeshKit) -> void:
	_bar(k)
	for row: float in [-1.0, 1.0]:
		for i in 3:
			var x := row * FieldRow.DEEP + (i - 1) * 0.235
			var z := 0.07 - 0.09 * (i % 2)
			k.rod(Vector3(x, 0.42, 0), Vector3(x, 0.20, z), 0.026, 0.022, 8, FieldLooks.BRASS)
			# A round share that curls the earth aside.
			k.blob(Vector3(x, 0.135, z), Vector3(0.030, 0.145, 0.145), FieldLooks.STEEL.lightened(0.10 * (i % 2)), 7, 16)
			k.blob(Vector3(x, 0.135, z), Vector3(0.050, 0.040, 0.040), FieldLooks.BRASS, 5, 9)


static func seeder(k: MeshKit) -> void:
	_bar(k, 0.36)
	# A long drawer for seeds with a rounded lid, and six little spouts.
	Homely._soft(k, Vector3(0, 0.555, 0.0), Vector3(1.62, 0.25, 0.34), 0.085, FieldLooks.WOOD)
	Homely._soft(k, Vector3(0, 0.705, 0.0), Vector3(1.68, 0.075, 0.39), 0.035, FieldLooks.CREAM)
	k.blob(Vector3(0, 0.765, 0), Vector3(0.10, 0.03, 0.04), FieldLooks.BRASS, 5, 10)
	for row: float in [-1.0, 1.0]:
		for i in 3:
			var x := row * FieldRow.DEEP + (i - 1) * 0.235
			k.rod(Vector3(x, 0.46, 0.03), Vector3(x, 0.17, 0.11), 0.040, 0.022, 9, FieldLooks.MINT)
		# A painted sprout on each half of the drawer.
		var at := Vector3(row * 0.42, 0.55, -0.176)
		k.rod(at - Vector3.UP * 0.06, at + Vector3.UP * 0.02, 0.011, 0.009, 6, FieldLooks.LEAF)
		for side: float in [-1.0, 1.0]:
			k.blob(at + Vector3(side * 0.042, 0.042, 0), Vector3(0.047, 0.023, 0.009), FieldLooks.LEAF, 5, 9, 0.0, null)


## The roller that presses the seeds in. Turns round X.
static func drum(k: MeshKit) -> void:
	k.rod(Vector3(-0.84, 0, -0.14), Vector3(0.84, 0, -0.14), 0.018, 0.018, 7, FieldLooks.BRASS)
	for row: float in [-1.0, 1.0]:
		k.rod(Vector3(row * FieldRow.DEEP - 0.33, 0, -0.14), Vector3(row * FieldRow.DEEP + 0.33, 0, -0.14), 0.115, 0.115, 16, FieldLooks.HONEY)
		for i in 4:
			k.hoop(Vector3(row * FieldRow.DEEP - 0.27 + 0.18 * i, 0, -0.14), 0.112, 0.014, FieldLooks.WOOD, Basis(Vector3.BACK, PI * 0.5), 18, 6)


static func sprayer(k: MeshKit) -> void:
	_bar(k, 0.40)
	# A barrel across, and a row of roses like on a can.
	k.rod(Vector3(-0.44, 0.64, 0.02), Vector3(0.44, 0.64, 0.02), 0.205, 0.205, 18, FieldLooks.WOOD)
	for x: float in [-0.44, 0.44]:
		k.blob(Vector3(x, 0.64, 0.02), Vector3(0.035, 0.20, 0.20), FieldLooks.WOOD.lightened(0.12), 6, 18)
	for x: float in [-0.31, 0.0, 0.31]:
		k.hoop(Vector3(x, 0.64, 0.02), 0.207, 0.016, FieldLooks.BRASS, Basis(Vector3.BACK, PI * 0.5), 26, 7)
	k.rod(Vector3(0, 0.83, 0.02), Vector3(0, 0.89, 0.02), 0.05, 0.04, 10, FieldLooks.BRASS)
	for row: float in [-1.0, 1.0]:
		for i in 2:
			var x := row * FieldRow.DEEP + (i - 0.5) * 0.36
			k.rod(Vector3(x, 0.40, 0), Vector3(x, 0.31, -0.10), 0.022, 0.020, 8, FieldLooks.BRASS)
			k.rod(Vector3(x, 0.31, -0.10), Vector3(x, 0.265, -0.145), 0.028, 0.066, 12, FieldLooks.BRASS)


static func picker(k: MeshKit) -> void:
	# A wide shallow scoop of wicker with the reel over it.
	Homely._soft(k, Vector3(0, 0.145, 0.14), Vector3(1.80, 0.06, 0.34), 0.028, FieldLooks.HONEY)
	Homely._soft(k, Vector3(0, 0.27, 0.30), Vector3(1.80, 0.26, 0.055), 0.026, FieldLooks.HONEY.darkened(0.06))
	for i in 11:
		k.rod(Vector3(-0.80 + 0.16 * i, 0.15, 0.00), Vector3(-0.80 + 0.16 * i, 0.10, -0.17), 0.020, 0.008, 7, FieldLooks.BRASS)
	for side: float in [-1.0, 1.0]:
		k.blob(Vector3(side * 0.90, 0.30, 0.07), Vector3(0.030, 0.20, 0.27), FieldLooks.MINT, 7, 16)


## Four soft slats that turn round X and comb the crops in.
static func reel(k: MeshKit) -> void:
	k.rod(Vector3(-0.90, 0, 0), Vector3(0.90, 0, 0), 0.026, 0.026, 8, FieldLooks.BRASS)
	for i in 5:
		var out := Vector3(0, cos(TAU * i / 5.0), sin(TAU * i / 5.0))
		Homely._soft(k, out * 0.235, Vector3(1.72, 0.030, 0.085), 0.014, [FieldLooks.CREAM, FieldLooks.CORAL][i % 2], Basis(Vector3.RIGHT, TAU * i / 5.0))
		for x: float in [-0.80, 0.0, 0.80]:
			k.rod(Vector3(x, 0, 0), Vector3(x, 0, 0) + out * 0.23, 0.014, 0.012, 6, FieldLooks.BRASS)


# ------------------------------------------------------------------ the trailer. Its middle is over its wheels.

static func cart(k: MeshKit) -> void:
	for i in 7:
		Homely._soft(k, Vector3(-0.60 + 0.20 * i, 0.50, 0.0), Vector3(0.195, 0.07, 2.00), 0.025, FieldLooks.WOOD.lightened(0.07 * (i % 2)))
	for side: float in [-1.0, 1.0]:
		for i in 2:
			Homely._soft(k, Vector3(side * 0.71, 0.63 + 0.155 * i, 0.16), Vector3(0.055, 0.14, 1.66), 0.024, FieldLooks.HONEY.darkened(0.05 * i))
		for z: float in [-0.62, 0.16, 0.94]:
			k.rod(Vector3(side * 0.745, 0.47, z), Vector3(side * 0.745, 0.90, z), 0.032, 0.030, 8, FieldLooks.BARK)
			k.blob(Vector3(side * 0.745, 0.91, z), Vector3.ONE * 0.042, FieldLooks.BRASS, 5, 9)
		# Mudguards.
		k.hoop(Vector3(side * 0.80, CART, 0.10), CART + 0.045, 0.028, FieldLooks.BARK, Basis(Vector3.BACK, PI * 0.5), 28, 7)
	for i in 2:
		Homely._soft(k, Vector3(0, 0.63 + 0.155 * i, 0.98), Vector3(1.42, 0.14, 0.055), 0.024, FieldLooks.HONEY.darkened(0.05 * i))
	# A bench for two with fat cushions.
	Homely._soft(k, Vector3(0, 0.80, -0.50), Vector3(1.46, 0.075, 0.46), 0.03, FieldLooks.WOOD)
	for side: float in [-1.0, 1.0]:
		Homely._soft(k, Vector3(side * 0.50, 0.66, -0.50), Vector3(0.10, 0.26, 0.36), 0.03, FieldLooks.BARK)
		k.blob(Vector3(side * 0.37, 0.865, -0.50), Vector3(0.315, 0.062, 0.235), FieldLooks.MINT if side < 0.0 else FieldLooks.CORAL.lightened(0.1), 7, 18)
	Homely._soft(k, Vector3(0, 1.10, -0.245), Vector3(1.40, 0.13, 0.05), 0.024, FieldLooks.HONEY)
	for x: float in [-0.60, 0.60]:
		k.rod(Vector3(x, 0.82, -0.28), Vector3(x, 1.17, -0.235), 0.028, 0.026, 8, FieldLooks.BARK)
	# Axle, and the pole to the hook.
	k.rod(Vector3(-0.74, CART, 0.10), Vector3(0.74, CART, 0.10), 0.040, 0.040, 8, FieldLooks.BARK)
	k.rod(Vector3(0, CART, 0.10), Vector3(0, 0.47, 0.10), 0.07, 0.07, 8, FieldLooks.BARK)
	k.rod(Vector3(0, 0.44, -0.90), Vector3(0, 0.45, -AXLE + 0.06), 0.042, 0.036, 9, FieldLooks.BARK)
	k.hoop(Vector3(0, 0.455, -AXLE), 0.075, 0.024, FieldLooks.BRASS, Basis.IDENTITY, 18, 7)
	# A lantern at the back corner.
	k.rod(Vector3(-0.70, 0.9, 1.02), Vector3(-0.70, 1.16, 1.05), 0.016, 0.013, 7, FieldLooks.BARK)
	k.blob(Vector3(-0.70, 1.06, 1.10), Vector3(0.050, 0.062, 0.050), MeshKit.glow(Color("ffb46b"), 0.5), 6, 10)
