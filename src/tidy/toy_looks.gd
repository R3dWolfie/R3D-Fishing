class_name ToyLooks
extends RefCounted
## The three wind-up toys: tin and painted wood, round, each with a brass key in its back. All of
## them look along +Z. What moves is told apart by numbers that shaders/toy_parts.gdshader knows.

const CREAM := Color("fbeed6")
const BRASS := Color("eec06a")
const INK := Color("2a2233")
const OAK := Color("ac6c43")
const HONEY := Color("dfad72")
const BARK := Color("63413a")
const COPPER := Color("d98850")
const PINK := Color("f29aa8")
const RED := TidyLooks.RED
const RED_DEEP := TidyLooks.RED_DEEP
const BLUE := Color("6ea9d8")
const BLUE_DEEP := Color("4d80b4")
const BUTTER := Color("f1d79a")
const PLUM := Color("8d6f86")
const PLUM_DEEP := Color("6d5269")
const EARTH := Color("7a4f3a")

enum Part { STILL, BODY, KEY, LEG, LID, PUPIL, BULB, STICK, CLAW_UP, CLAW_LOW, HEAD, CAP, BUBBLE, TOOL, STALK }
const ON_HEAD := 0.5

const CELLS := 6                   # crosses in the crab's scissor arm, like in the shader
const STICK_LONG := 0.24
const FOLDED := 0.13
const REACH := 1.22                # how far it goes out at most
const SHOULDER := Vector3(0.355, 0.37, 0.22)
const SNAIL_NECK := Vector3(0, 0.2, 0.26)
const SNAIL_TUCK := Vector3(0, -0.17, -0.02)
const SNAIL_KEY := Vector3(0, 0.76, -0.24)
const SNAIL_ROSE := Vector3(-0.27, 0.83, 0.42)     # where the water comes out
const MOLE_NECK := Vector3(0, 0.12, 0)
const MOLE_KEY := Vector3(0, 0.27, -0.17)
const TUB_SOIL := 0.4              # how high the earth stands in the mole's tub
const TUB_WIDE := 0.4

static var _mats := {}


## One look for all that move, with each toy's own joints.
static func material(kind: String) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/toy_parts.gdshader")
		match kind:
			TidyData.CRAB:
				m.set_shader_parameter("shoulder", SHOULDER)
			TidyData.SNAIL:
				m.set_shader_parameter("shoulder", Vector3.ZERO)
				m.set_shader_parameter("neck", SNAIL_NECK)
				m.set_shader_parameter("tuck_to", SNAIL_TUCK)
				m.set_shader_parameter("key_axis", Vector3(0, 0.86, -0.51).normalized())
				m.set_shader_parameter("sway", 0.3)
			TidyData.MOLE:
				m.set_shader_parameter("shoulder", Vector3.ZERO)
				m.set_shader_parameter("neck", MOLE_NECK)
				m.set_shader_parameter("key_axis", Vector3(0, 0.64, -0.77).normalized())
				m.set_shader_parameter("sway", 0.22)
				m.set_shader_parameter("digs", true)
		_mats[kind] = m
	return _mats[kind]


static func _add(k: MeshKit, s: Soft, part: Part, pivot := Vector3.ZERO, more := 0.0) -> void:
	TidyLooks.join(k, s, Vector4(pivot.x, pivot.y, pivot.z, part + more))


static func _stick(s: Soft, a: Vector3, b: Vector3, r0: float, r1: float, c: Color) -> void:
	TidyLooks._stick(s, a, b, r0, r1, c)


## The big brass key, the same on all three: a stem and two round ears.
static func _key(k: MeshKit, foot: Vector3, way: Vector3, size := 1.0) -> void:
	var s := Soft.new()
	way = way.normalized()
	var turn := Basis(Quaternion(Vector3.UP, way)) if way != Vector3.UP else Basis.IDENTITY
	_stick(s, foot - way * 0.05, foot + way * 0.17 * size, 0.03 * size, 0.028 * size, BRASS.darkened(0.12))
	for x: float in [-1.0, 1.0]:
		s.ring(foot + turn * (Vector3(0.1 * x, 0.235, 0) * size), Vector2(0.08, 0.08) * size, 0.031 * size, BRASS, turn * Basis(Vector3.RIGHT, PI / 2))
	s.ball(foot + way * 0.215 * size, Vector3.ONE * 0.05 * size, BRASS.lightened(0.1), Basis.IDENTITY, 7)
	_add(k, s, Part.KEY, foot)


## One eye: a white ball in a hood, with a lid that shuts and a pupil that looks at things.
static func _eye(k: MeshKit, body: Soft, at: Vector3, r: float, hood: Color, more := 0.0) -> void:
	body.ball(at, Vector3.ONE * r, Color("fffaf0"), Basis.IDENTITY, 8)
	body.ball(at - Vector3(0, -0.005, 0.023) * r * 12.0, Vector3(1.1, 1.12, 1.07) * r, hood, Basis.IDENTITY, 8)
	var pupil := Soft.new()
	pupil.ball(at + Vector3(0, 0.005, r * 0.72), Vector3(0.54, 0.62, 0.37) * r, INK, Basis.IDENTITY, 6)
	pupil.ball(at + Vector3(0.19, 0.33, 0.99) * r, Vector3.ONE * r * 0.17, Color.WHITE, Basis.IDENTITY, 4)
	_add(k, pupil, Part.PUPIL, at, more)
	var lid := Soft.new()
	lid.ball(at + Vector3(0, 0.002, 0.002), Vector3(1.13, 1.09, 1.15) * r, hood.lightened(0.1), Basis.IDENTITY, 8)
	for i in 5:
		var a := -0.7 + 0.35 * i
		lid.ball(at + Vector3(sin(a) * 0.77, -cos(a) * 0.37, cos(a * 0.7) * 1.04) * r, Vector3(0.2, 0.12, 0.15) * r, hood.darkened(0.45), Basis.IDENTITY, 4)
	_add(k, lid, Part.LID, at, more)


## A smooth line along many points, far lighter than limbs with a ball at every joint.
static func _tube(s: Soft, points: Array, radii: Array, c: Color, sides := 6) -> void:
	var up := Vector3.UP
	for i in points.size() - 1:
		if absf((points[i + 1] - points[i]).normalized().dot(up)) > 0.95:
			up = Vector3.RIGHT
			break
	var was: Array = []
	var side := Vector3.ZERO
	for i in points.size():
		var way: Vector3 = (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		side = (side - way * side.dot(way)).normalized() if i > 0 else way.cross(up).normalized()
		var over := way.cross(side)
		var ring: Array = []
		for j in sides:
			var a := TAU * j / sides
			ring.append(side * cos(a) + over * sin(a))
		if i > 0:
			for j in sides:
				var k := (j + 1) % sides
				var a: Vector3 = points[i - 1] + was[j] * radii[i - 1]
				var b: Vector3 = points[i - 1] + was[k] * radii[i - 1]
				var d: Vector3 = points[i] + ring[j] * radii[i]
				var e: Vector3 = points[i] + ring[k] * radii[i]
				# The outside is where the corners go round to the right.
				var turn := [a, b, e, a, e, d]
				var out := [was[j], was[k], ring[k], was[j], ring[k], ring[j]]
				if (e - a).cross(b - a).dot(was[j]) < 0.0:
					turn = [a, e, b, a, d, e]
					out = [was[j], ring[k], was[k], was[j], ring[j], ring[k]]
				s.verts.append_array(turn)
				s.norms.append_array(out)
				s.cols.append_array([c, c, c, c, c, c])
		was = ring
	for end: int in [0, points.size() - 1]:
		s.ball(points[end], Vector3.ONE * float(radii[end]), c, Basis.IDENTITY, 5)


static func _smile(s: Soft, at: Vector3, wide: float, c: Color) -> void:
	s.arc(Transform3D(Basis.IDENTITY, at + Vector3(0, wide * 0.7, 0)), Vector2(wide, wide * 0.75), PI * 1.18, PI * 1.82, 0.0115, c, 5)


## A nightcap with a bobble, for whoever has run down.
static func _nightcap(k: MeshKit, at: Vector3, r: float, a: Color, b: Color, more := 0.0, back := 1.3) -> void:
	var s := Soft.new()
	var rows: Array = []
	var turns := 16
	for i in 9:
		var t := i / 8.0
		var wide := r * pow(1.0 - t, 0.8) + 0.012
		# It leans back and to one side.
		var middle := Vector3(r * (2.4 - back) * t * t, r * 2.3 * (t - 0.42 * t * t), -r * back * t * t)
		var row: Array[Vector3] = []
		for j in turns:
			var turn := TAU * j / turns
			row.append(at + middle + Vector3(cos(turn) * wide, 0, sin(turn) * wide))
		rows.append(row)
	s.sheet(rows, func(i: int, _j: int) -> Color: return a if i % 2 else b, at + Vector3(0, r * 0.4, 0), true, false)
	s.ring(at, Vector2(r, r) * 1.02, r * 0.2, CREAM)
	s.ball(at + Vector3(r * (2.42 - back), r * 1.32, -r * back * 1.01), Vector3.ONE * r * 0.32, CREAM, Basis.IDENTITY, 7)
	_add(k, s, Part.CAP, at, more)


# ------------------------------------------------------------------ crab

## With scissors on a long arm beside a bed, or with a pick or a scoop beside a rock.
static func crab(k: MeshKit, tool: String, awake := true) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0.34, 0.12), Vector3(0.385, 0.225, 0.3), RED, Basis.IDENTITY, 11)
	s.ball(Vector3(0, 0.26, 0.14), Vector3(0.345, 0.155, 0.275), CREAM, Basis.IDENTITY, 9)
	s.ring(Vector3(0, 0.305, 0.12), Vector2(0.385, 0.303), 0.023, BRASS)
	# Painted freckles, the way tin toys have them.
	for spot: Vector3 in [Vector3(-0.19, 0.49, 0.17), Vector3(0.2, 0.485, 0.12), Vector3(-0.27, 0.435, 0.02), Vector3(0.11, 0.53, 0.24), Vector3(0.28, 0.435, 0.2)]:
		s.ball(spot, Vector3(0.046, 0.02, 0.046), CREAM, Basis(Vector3.BACK, -spot.x * 1.8) * Basis(Vector3.RIGHT, (spot.z - 0.12) * 1.8), 5)
	for x: float in [-1.0, 1.0]:
		_stick(s, Vector3(0.12 * x, 0.46, 0.3), Vector3(0.135 * x, 0.6, 0.35), 0.03, 0.027, RED)
		_eye(k, s, Vector3(0.135 * x, 0.65, 0.355), 0.082, RED)
		s.ball(Vector3(0.2 * x, 0.375, 0.375), Vector3(0.045, 0.03, 0.022), Color("f6a9b4"), Basis.IDENTITY, 5)
	_smile(s, Vector3(0, 0.36, 0.424), 0.056, RED_DEEP.darkened(0.25))
	# The small claw, held close.
	_stick(s, Vector3(-0.32, 0.33, 0.24), Vector3(-0.42, 0.36, 0.38), 0.055, 0.055, RED)
	s.ball(Vector3(-0.42, 0.42, 0.45), Vector3(0.1, 0.09, 0.115), RED.lightened(0.1), Basis.IDENTITY, 8)
	s.drop(Vector3(-0.45, 0.45, 0.5), Vector3(-0.44, 0.51, 0.66), 0.05, 0.05, RED.lightened(0.16), true)
	s.drop(Vector3(-0.38, 0.41, 0.5), Vector3(-0.37, 0.4, 0.64), 0.045, 0.045, RED.lightened(0.16), true)
	_add(k, s, Part.BODY)
	var bulb := Soft.new()
	bulb.ball(Vector3(-0.17, 0.57, -0.02), Vector3.ONE * 0.052, MeshKit.glow(Color("ffdf8a"), 0.9), Basis.IDENTITY, 7)
	_add(k, bulb, Part.BULB)
	var pack := Soft.new()
	pack.ball(Vector3(-0.165, 0.522, -0.015), Vector3(0.05, 0.03, 0.05), BRASS, Basis.IDENTITY, 6)
	_basket(pack, Vector3(0, 0, -0.28))
	for x: float in [-0.16, 0.16]:
		_stick(pack, Vector3(x, 0.51, -0.05), Vector3(x * 1.1, 0.47, -0.1), 0.022, 0.022, BARK)
	_add(k, pack, Part.BODY)
	for x: float in [-1.0, 1.0]:
		for j in 3:
			var leg := Soft.new()
			var z := -0.1 + j * 0.17
			leg.chain([Vector3(0.24 * x, 0.27, z), Vector3(0.4 * x, 0.25, z * 1.18), Vector3(0.485 * x, 0.15, z * 1.32), Vector3(0.49 * x, 0.05, z * 1.36)], [0.062, 0.06, 0.053, 0.045], func(n: int) -> Color: return RED_DEEP.lightened(0.1 - 0.05 * n))
			leg.ball(Vector3(0.49 * x, 0.036, z * 1.36), Vector3(0.056, 0.037, 0.056), BRASS, Basis.IDENTITY, 6)
			_add(k, leg, Part.LEG, Vector3.ZERO, 0.02 + 0.13 * j + (0.45 if x > 0.0 else 0.0))
	_key(k, Vector3(0, 0.56, 0.05), Vector3.UP, 1.08)
	if tool == "arm":
		_scissors(k)
	else:
		_hand_tool(k, tool)
	if awake:
		_nightcap(k, Vector3(0, 0.535, 0.19), 0.13, Color("7fa7d6"), Color("dfe9f5"))


static func _basket(s: Soft, at: Vector3) -> void:
	var weave: Array = []
	for i in 8:
		var row: Array[Vector3] = []
		for n in 18:
			var a := TAU * n / 18.0
			var r := 0.195 + 0.0115 * i + 0.008 * (1.0 if (i + n) % 2 else -1.0)
			row.append(at + Vector3(cos(a) * r, 0.17 + i * 0.047, sin(a) * r))
		weave.append(row)
	s.sheet(weave, func(i: int, n: int) -> Color: return HONEY if (i + n) % 2 else OAK, at + Vector3(0, 0.3, 0), true, true)
	s.ring(at + Vector3(0, 0.51, 0), Vector2(0.28, 0.28), 0.036, HONEY.lightened(0.12))
	s.ball(at + Vector3(0, 0.2, 0), Vector3(0.18, 0.03, 0.18), BARK, Basis.IDENTITY, 7)


## Crossed brass sticks that shoot out and fold up again, and a claw at the end.
static func _scissors(k: MeshKit) -> void:
	var s := Soft.new()
	s.ball(SHOULDER - Vector3(0.02, 0, 0.02), Vector3.ONE * 0.075, RED, Basis.IDENTITY, 8)
	_add(k, s, Part.BODY)
	for i in CELLS:
		for way: float in [1.0, -1.0]:
			var shape := Soft.new()
			# Flat bars with round ends: how far along each point is goes into its number.
			var sides := 8
			var rows: Array = []
			for u: float in [-0.04, 0.0, 0.5, 1.0, 1.04]:
				var thin := 0.55 if u < 0.0 or u > 1.0 else 1.0
				var row: Array[Vector3] = []
				for j in sides:
					var a := TAU * (j + 0.5) / sides
					row.append(Vector3(cos(a) * 0.012 * thin, sin(a) * 0.024 * thin, u))
				rows.append(row)
			shape.sheet(rows, func(_i: int, _j: int) -> Color: return BRASS.darkened(0.06 if way > 0.0 else 0.2), Vector3(0, 0, 0.5), true, false)
			var deep := 0.014 * way
			for n in shape.verts.size():
				var u := shape.verts[n].z
				k.verts.append(Vector3(shape.verts[n].x, shape.verts[n].y, 0))
				k.norms.append(Vector3(shape.norms[n].x, shape.norms[n].y, 0).normalized())
				k.cols.append(shape.cols[n])
				k._moves.append_array([i + u, way * (1.0 - 2.0 * u), deep, Part.STICK + (0.0 if way > 0.0 else 0.5)])
	for up in 2:
		var claw := Soft.new()
		var side := 1.0 if up == 0 else -1.0
		claw.ball(Vector3(0, 0.0, 0.03), Vector3(0.05, 0.05, 0.05), BRASS, Basis.IDENTITY, 7)
		claw.chain([Vector3(0, 0.02 * side, 0.04), Vector3(0, 0.085 * side, 0.12), Vector3(0, 0.075 * side, 0.21)], [0.045, 0.052, 0.04], func(_n: int) -> Color: return RED.lightened(0.12))
		claw.drop(Vector3(0, 0.077 * side, 0.2), Vector3(0, 0.005 * side, 0.31), 0.042, 0.04, RED.lightened(0.18), true)
		for i in 3:
			claw.ball(Vector3(0, (0.045 - 0.01 * i) * side, 0.13 + 0.045 * i), Vector3.ONE * 0.017, CREAM, Basis.IDENTITY, 4)
		_add(k, claw, Part.CLAW_UP if up == 0 else Part.CLAW_LOW)


## The big claw and what it holds, all turning at the shoulder.
static func _hand_tool(k: MeshKit, tool: String) -> void:
	var kit := MeshKit.new()
	kit.parts = true
	TidyLooks._tool(kit, tool)
	k.verts.append_array(kit.verts)
	k.norms.append_array(kit.norms)
	k.cols.append_array(kit.cols)
	for i in range(0, kit._moves.size(), 4):
		k._moves.append_array([kit._moves[i], kit._moves[i + 1], kit._moves[i + 2], float(Part.TOOL)])


## How flat the scissor arm lies: where its end is, from the crab's middle.
static func tip(reach: float, up: float) -> Vector3:
	return SHOULDER + Basis(Vector3.RIGHT, -up) * Vector3(0, 0, FOLDED + reach + 0.17)


# ------------------------------------------------------------------ snail

## A round watering can on a soft foot, with a face. The spout goes past its left ear, if it had one.
static func snail(k: MeshKit, awake := true) -> void:
	var s := Soft.new()
	# The foot, with a brass hem.
	s.ball(Vector3(0, 0.1, -0.02), Vector3(0.2, 0.105, 0.4), BUTTER, Basis.IDENTITY, 10)
	s.drop(Vector3(0, 0.09, -0.2), Vector3(0, 0.035, -0.6), 0.155, 0.085, BUTTER, true, Vector3.UP)
	s.ring(Vector3(0, 0.045, -0.02), Vector2(0.2, 0.385), 0.022, BRASS)
	# The can.
	var middle := Vector3(0, 0.45, -0.1)
	s.ball(middle, Vector3(0.29, 0.3, 0.31), BLUE, Basis.IDENTITY, 12)
	s.ring(Vector3(0, 0.205, -0.1), Vector2(0.185, 0.2), 0.034, BRASS)
	for x: float in [-1.0, 1.0]:
		_spiral(s, middle, Vector3(0.29, 0.3, 0.31), x)
	s.ring(Vector3(0, 0.735, -0.14), Vector2(0.115, 0.115), 0.027, BLUE_DEEP, Basis(Vector3.RIGHT, -0.13))
	s.ball(Vector3(0, 0.733, -0.14), Vector3(0.105, 0.03, 0.105), BLUE_DEEP.darkened(0.2), Basis(Vector3.RIGHT, -0.13), 7)
	# A handle behind, big enough for a paw.
	var grip: Array = []
	var thick: Array = []
	for i in 10:
		var a := PI * (0.62 - 1.2 * i / 9.0)
		grip.append(Vector3(0, 0.5 + sin(a) * 0.17, -0.38 - cos(a) * 0.17))
		thick.append(0.033)
	_tube(s, grip, thick, BLUE_DEEP, 9)
	# The spout and its rose.
	s.chain([Vector3(-0.17, 0.4, 0.1), Vector3(-0.28, 0.45, 0.2), Vector3(-0.29, 0.6, 0.27), Vector3(-0.27, 0.74, 0.35)], [0.07, 0.055, 0.046, 0.04], func(_n: int) -> Color: return BLUE_DEEP)
	var way := Vector3(0.05, 0.62, 0.78).normalized()
	var turn := Basis(Quaternion(Vector3.UP, way))
	s.drop(SNAIL_ROSE + way * 0.01, SNAIL_ROSE - way * 0.17, 0.088, 0.088, BLUE_DEEP, true)
	s.ball(SNAIL_ROSE, Vector3(0.088, 0.024, 0.088), CREAM, turn, 8)
	s.ring(SNAIL_ROSE, Vector2(0.086, 0.086), 0.016, BRASS, turn)
	for i in 7:
		var a := TAU * i / 6.0
		var out := Vector3.ZERO if i == 6 else Vector3(cos(a), 0, sin(a)) * 0.05
		s.ball(SNAIL_ROSE + turn * (out + Vector3(0, 0.0225, 0)), Vector3(0.011, 0.006, 0.011), INK, turn, 4)
	_add(k, s, Part.BODY)
	# Neck and head: these go in at night.
	var h := Soft.new()
	h.chain([Vector3(0, 0.12, 0.2), Vector3(0, 0.22, 0.32), Vector3(0, 0.37, 0.38), Vector3(0, 0.47, 0.4)], [0.125, 0.125, 0.115, 0.12], func(_n: int) -> Color: return BUTTER)
	h.ball(Vector3(0, 0.51, 0.42), Vector3(0.175, 0.15, 0.165), BUTTER, Basis.IDENTITY, 10)
	for x: float in [-1.0, 1.0]:
		h.ball(Vector3(0.115 * x, 0.48, 0.525), Vector3(0.04, 0.028, 0.02), Color("f3a58f"), Basis(Vector3.UP, 0.6 * x), 5)
	_smile(h, Vector3(0, 0.455, 0.573), 0.052, BARK)
	_add(k, h, Part.HEAD)
	for x: float in [-1.0, 1.0]:
		var stalk := Soft.new()
		stalk.chain([Vector3(0.07 * x, 0.6, 0.41), Vector3(0.09 * x, 0.7, 0.42), Vector3(0.105 * x, 0.77, 0.425)], [0.034, 0.03, 0.028], func(_n: int) -> Color: return BUTTER)
		_eye(k, stalk, Vector3(0.108 * x, 0.815, 0.43), 0.07, BUTTER.darkened(0.06), ON_HEAD)
		_add(k, stalk, Part.STALK, Vector3(x, 0, 0))
	_key(k, SNAIL_KEY, Vector3(0, 0.86, -0.51), 1.0)
	if awake:
		for x: float in [-1.0, 1.0]:           # one for each eye
			_nightcap(k, Vector3(0.108 * x, 0.862, 0.42), 0.062, Color("e58c7a"), Color("fbe3d2"), ON_HEAD, 1.3)


## A cream line that winds inward on the side of the can.
static func _spiral(s: Soft, middle: Vector3, radii: Vector3, side: float) -> void:
	var points: Array = []
	var thick: Array = []
	var steps := 40
	for i in steps + 1:
		var t := float(i) / steps
		var a := 0.5 + t * TAU * 2.1
		var r := lerpf(0.88, 0.1, t)
		var z := cos(a) * r * side
		var y := sin(a) * r
		var x := sqrt(maxf(0.0, 1.0 - y * y - z * z)) * side
		points.append(middle + Vector3(x, y, z) * radii * 1.012)
		thick.append(lerpf(0.017, 0.026, t))
	_tube(s, points, thick, CREAM)


# ------------------------------------------------------------------ mole

## What stays when the mole is away: a tub of earth.
static func tub(k: MeshKit) -> void:
	var s := Soft.new()
	var rows: Array = []
	for i in 7:
		var t := i / 6.0
		var r := lerpf(0.33, TUB_WIDE, t) + 0.03 * sin(PI * t)
		var row: Array[Vector3] = []
		for j in 28:
			var a := TAU * j / 28.0
			row.append(Vector3(cos(a) * r, 0.02 + t * 0.4, sin(a) * r))
		rows.append(row)
	s.sheet(rows, func(_i: int, j: int) -> Color: return HONEY.darkened(0.05) if (j / 2) % 2 else OAK.lightened(0.16), Vector3(0, 0.2, 0), true, true)
	s.ball(Vector3(0, 0.03, 0), Vector3(0.32, 0.03, 0.32), BARK, Basis.IDENTITY, 8)
	for at: Vector2 in [Vector2(0.1, 0.366), Vector2(0.31, 0.407)]:
		s.ring(Vector3(0, at.x, 0), Vector2(at.y, at.y), 0.02, BRASS)
	s.ring(Vector3(0, 0.425, 0), Vector2(TUB_WIDE, TUB_WIDE), 0.028, HONEY.lightened(0.1))
	s.ball(Vector3(0, TUB_SOIL - 0.03, 0), Vector3(0.385, 0.06, 0.385), EARTH, Basis.IDENTITY, 9)
	for i in 9:
		var a := i * 2.4
		s.ball(Vector3(cos(a) * (0.29 + 0.02 * (i % 3)), TUB_SOIL + 0.005, sin(a) * (0.29 + 0.02 * (i % 3))), Vector3(0.06, 0.04, 0.055), EARTH.lightened(0.05 * (i % 3)), Basis(Vector3.UP, a), 5)
	# A small tin plate with a carrot on it, so it's known whose tub this is.
	s.ball(Vector3(0, 0.215, 0.388), Vector3(0.085, 0.07, 0.02), CREAM, Basis.IDENTITY, 8)
	s.drop(Vector3(-0.018, 0.228, 0.407), Vector3(0.05, 0.195, 0.403), 0.024, 0.012, Color("ee8f3c"), true)
	s.drop(Vector3(-0.022, 0.23, 0.406), Vector3(-0.06, 0.25, 0.402), 0.018, 0.009, Color("7fb04f"))
	TidyLooks.join(k, s)


## The mole from the waist up, standing on the ground it comes out of. It wears brass spectacles
## as thick as jar bottoms, and still doesn't see much.
static func mole(k: MeshKit, awake := true) -> void:
	var s := Soft.new()
	s.ball(Vector3(0, 0.1, 0), Vector3(0.195, 0.27, 0.18), PLUM, Basis.IDENTITY, 10)
	s.ball(Vector3(0, 0.08, 0.035), Vector3(0.155, 0.21, 0.165), CREAM.darkened(0.04), Basis.IDENTITY, 9)
	s.ring(Vector3(0, 0.02, 0), Vector2(0.196, 0.181), 0.018, BRASS)
	s.ball(Vector3(0, 0.335, 0.01), Vector3(0.2, 0.175, 0.185), PLUM, Basis.IDENTITY, 10)
	# Snout, nose, two teeth.
	s.ball(Vector3(0, 0.29, 0.15), Vector3(0.105, 0.075, 0.1), CREAM, Basis.IDENTITY, 8)
	s.ball(Vector3(0, 0.325, 0.245), Vector3(0.06, 0.05, 0.048), PINK, Basis.IDENTITY, 8)
	s.ball(Vector3(-0.018, 0.345, 0.278), Vector3(0.015, 0.012, 0.01), Color("fbd9dd"), Basis.IDENTITY, 4)
	for x: float in [-1.0, 1.0]:
		s.box(Vector3(0.014 * x, 0.228, 0.218), Vector3(0.025, 0.04, 0.014), Color("fffaf0"))
		s.ball(Vector3(0.135 * x, 0.285, 0.13), Vector3(0.035, 0.024, 0.02), PINK, Basis(Vector3.UP, 0.7 * x), 5)
		s.ball(Vector3(0.175 * x, 0.42, -0.04), Vector3(0.04, 0.045, 0.02), PLUM_DEEP, Basis(Vector3.UP, 0.9 * x), 6)
	for i in 3:
		s.drop(Vector3(0.02 * (i - 1), 0.49, 0.0), Vector3(0.05 * (i - 1), 0.565 + 0.015 * (i % 2), 0.03), 0.018, 0.016, PLUM_DEEP)
	_add(k, s, Part.HEAD)
	# The eyes are big because of the glass in front of them.
	for x: float in [-1.0, 1.0]:
		var e := Soft.new()
		var at := Vector3(0.078 * x, 0.405, 0.148)
		var turn := Basis(Vector3.UP, 0.32 * x) * Basis(Vector3.RIGHT, PI / 2 - 0.12)
		_eye(k, e, at, 0.062, PLUM, ON_HEAD)
		e.ring(at + Vector3(0.006 * x, 0, 0.045), Vector2(0.074, 0.074), 0.0145, BRASS, turn)
		_stick(e, at + Vector3(0.074 * x, 0.01, 0.02), Vector3(0.185 * x, 0.415, -0.02), 0.009, 0.009, BRASS)
		_add(k, e, Part.HEAD)
	var bridge := Soft.new()
	bridge.limb(Vector3(-0.014, 0.41, 0.2), Vector3(0.014, 0.41, 0.2), 0.011, 0.011, BRASS, true, 6)
	_add(k, bridge, Part.HEAD)
	# Broad pink paws, resting on the edge of the hole.
	for x: float in [-1.0, 1.0]:
		var paw := Soft.new()
		_stick(paw, Vector3(0.16 * x, 0.17, 0.04), Vector3(0.21 * x, 0.08, 0.13), 0.055, 0.05, PLUM)
		paw.ball(Vector3(0.21 * x, 0.055, 0.17), Vector3(0.075, 0.036, 0.075), PINK, Basis.IDENTITY, 7)
		for i in 4:
			var a := (-0.75 + 0.5 * i) + 0.25 * x
			paw.drop(Vector3(0.21 * x, 0.052, 0.17) + Vector3(sin(a), 0, cos(a)) * 0.05, Vector3(0.21 * x, 0.03, 0.17) + Vector3(sin(a), 0, cos(a)) * 0.115, 0.02, 0.018, CREAM, true)
		_add(k, paw, Part.HEAD)
	_key(k, MOLE_KEY, Vector3(0, 0.64, -0.77), 0.82)
	if awake:
		_nightcap(k, Vector3(0, 0.465, -0.01), 0.125, Color("8bb18a"), Color("e8f0da"), ON_HEAD)


## Loose earth round a hole in a bed, for as long as somebody looks out of it.
static func mound() -> ArrayMesh:
	return TidyLooks.mesh("toy_mound", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.ball(Vector3(0, -0.01, 0), Vector3(0.215, 0.035, 0.205), EARTH.darkened(0.08), Basis.IDENTITY, 7)
		for i in 11:
			var a := TAU * i / 11.0 + 0.2 * (i % 2)
			s.ball(Vector3(cos(a) * 0.2, 0.015, sin(a) * 0.19), Vector3(0.062, 0.045 + 0.012 * (i % 3), 0.055), EARTH.lightened(0.04 * (i % 3)), Basis(Vector3.UP, a), 5)
		TidyLooks.join(k, s))


# ------------------------------------------------------------------ whole pieces

## For icons and the ghost in your paws. Nobody is asleep there.
static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		TidyData.CRAB:
			k.parts = true
			_posed(k, kind, func(kit: MeshKit) -> void: crab(kit, "arm", false))
		TidyData.SNAIL:
			k.parts = true
			_posed(k, kind, func(kit: MeshKit) -> void: snail(kit, false))
		TidyData.MOLE:
			tub(k)
			_posed(k, kind, func(kit: MeshKit) -> void: mole(kit, false), Vector3(0, TUB_SOIL, 0))
		_:
			return false
	return true


## The shape without its shader: arm folded, eyes open.
static func _posed(k: MeshKit, _kind: String, make: Callable, up := Vector3.ZERO) -> void:
	var kit := MeshKit.new()
	kit.parts = true
	make.call(kit)
	var step := FOLDED / CELLS
	var high := sqrt(STICK_LONG * STICK_LONG - step * step) * 0.5
	var turn := Basis(Vector3.RIGHT, -0.6)
	for i in kit.verts.size():
		var w := kit._moves[i * 4 + 3]
		var part := int(w + 0.01)
		var v := kit.verts[i]
		var n := kit.norms[i]
		if part == Part.LID:
			v = Vector3(kit._moves[i * 4], kit._moves[i * 4 + 1], kit._moves[i * 4 + 2])
		elif part == Part.STICK:
			var way := -1.0 if fmod(w + 0.01, 1.0) > 0.4 else 1.0
			var across := Vector2(step, way * 2.0 * high).normalized()
			n = turn * Vector3(n.x, n.y * across.x, n.y * across.y)
			v = SHOULDER + turn * Vector3(v.x + kit._moves[i * 4 + 2], kit._moves[i * 4 + 1] * high + v.y * across.x, kit._moves[i * 4] * step + v.y * across.y)
		elif part == Part.CLAW_UP or part == Part.CLAW_LOW:
			var open := Basis(Vector3.RIGHT, -0.2 if part == Part.CLAW_UP else 0.2)
			v = SHOULDER + turn * (open * v + Vector3(0, 0, FOLDED))
			n = turn * open * n
		k.verts.append(v + up)
		k.norms.append(n)
		k.cols.append(kit.cols[i])
		if k.parts:
			k._moves.append_array([0.0, 0.0, 0.0, 0.0])


## Everything that moves, for the test that looks for shapes that are inside out.
static func shapes() -> Dictionary:
	var out := {}
	for one: Array in [["crab", func(k: MeshKit) -> void: _posed(k, "", func(kit: MeshKit) -> void: crab(kit, "arm"))], ["digging crab", func(k: MeshKit) -> void: crab(k, "pick")],
			["snail", func(k: MeshKit) -> void: snail(k)], ["mole", func(k: MeshKit) -> void: mole(k)], ["tub", tub]]:
		var k := MeshKit.new()
		k.parts = one[0] != "tub"
		(one[1] as Callable).call(k)
		out["wind-up " + str(one[0])] = k.commit()
	out["mole hill"] = mound()
	return out
