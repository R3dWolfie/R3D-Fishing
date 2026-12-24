class_name HazelnutModel
extends RefCounted
## The Hazelnut: one round nut lying on its side, its front half glass, with a leafy
## husk round its tail and a pale round nose that is a face. The eyes are its lamps.

const MIDDLE := Vector3(0, 0.30, 0.04)
const SIZE := Vector3(0.70, 0.93, 0.90)
const TIP := 0.02                    # how far the tail end is drawn out to a point
const TILT := 1.08                   # how far up the glass looks, in radians
const OPEN := 0.90                   # how wide the glass opens, from its middle
const LAMP := Vector3(0, 0.29, -0.93)
const STACK := Vector3(0.17, 1.36, 0.52)
const SCOPE := Vector3(-0.38, 0.95, 0.35)     # a short one, standing on the hood
const RING := Vector3(0, 1.20, 0.34)  # what it hangs by
const SEATS := [Vector3(0, -0.36, -0.04), Vector3(0, -0.06, 1.42)]
const NUT := Color("a5652f")
const PALE := Color("dba862")
const CAP := Color("f8e0a9")
const HUSK := Color("7fae4e")
const LEAF := Color("5f9a4a")
const TWIG := Color("7c5636")
const COPPER := WalnutModel.COPPER
const BRASS := WalnutModel.BRASS
const INK := Color("33241f")
const BLUSH := Color("ea9a7c")
const ROUND := 32

static var _glass_mat: ShaderMaterial
static var _leaf_tone := LEAF


static func _mesh(key: String, build: Callable) -> ArrayMesh:
	return WalnutModel._make("hazel_" + key, func(k: MeshKit) -> void:
		var s := Soft.new()
		build.call(s)
		DeepLooks.join(k, s))


static func dress(parent: Node3D) -> Dictionary:
	var fixed := WalnutModel.mesh(parent, _mesh("fixed", _fittings))
	var shell := WalnutModel.mesh(parent, _mesh("shell", _shell), ShipParts.paint_material(99.0, true))
	var cap := WalnutModel.mesh(parent, _mesh("cap", _cap), ShipParts.paint_material(-99.0, true))
	var scratches := WalnutModel.mesh(parent, _mesh("scuffs", _scuffs))
	scratches.visible = false
	if _glass_mat == null:
		_glass_mat = ShaderMaterial.new()
		_glass_mat.shader = preload("res://shaders/sub_glass.gdshader")
		_glass_mat.set_shader_parameter("middle", MIDDLE)
		_glass_mat.set_shader_parameter("radii", SIZE)
		_glass_mat.render_priority = 2
	var glass := WalnutModel.mesh(parent, _mesh("glass", _bubble), _glass_mat)
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fins: Array[MeshInstance3D] = []
	for side: float in [-1.0, 1.0]:
		var fin := WalnutModel.mesh(parent, fin_mesh(side, LEAF))
		fin.position = Vector3(0.66 * side, 0.02, 0.10)
		fins.append(fin)
	var eyes := {}
	for look: String in ["open", "lit", "shut", "glad"]:
		var node := WalnutModel.mesh(parent, _mesh("eyes_" + look, _eyes.bind(look)))
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visible = look == "open"
		eyes[look] = node
	var label := Label3D.new()
	label.position = Vector3(0.752, 0.555, -0.07)
	label.rotation = Vector3(0, PI * 0.5, 0)
	label.font_size = 40
	label.pixel_size = 0.0031
	label.outline_size = 0
	label.modulate = INK
	label.width = 210.0
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	parent.add_child(label)
	return {"fixed": fixed, "shell": shell, "glass": glass, "fins": fins, "wick": eyes.lit, "eyes": eyes, "label": label, "scuffs": scratches, "hulls": [shell, cap], "cap": cap}


## Its own paints: leaf colour and hats. The hull colours go on by themselves.
static func wear(model: Dictionary, looks: Dictionary) -> void:
	var tone := ShipLooks.colour(ShipLooks.pick_of(looks, "fins"), LEAF)
	for i in model.fins.size():
		model.fins[i].mesh = fin_mesh(-1.0 if i == 0 else 1.0, tone)
	var hat := ShipLooks.pick_of(looks, "periscope")
	if not model.has("extras"):
		ShipParts._keep(model, "extras", WalnutModel.mesh(model.shell.get_parent(), null))
	model.extras.visible = hat > 0
	model.extras.mesh = WalnutModel._make("hazel_scope:%d" % hat, func(k: MeshKit) -> void: ShipParts._periscope(k, hat, SCOPE, 0.46)) if hat > 0 else null


static func fin_mesh(side: float, tone: Color) -> ArrayMesh:
	_leaf_tone = tone
	var made := _mesh("fin%s:%s" % [side, tone.to_html(false)], _fin.bind(side))
	_leaf_tone = LEAF
	return made


# ------------------------------------------------------------------ the round of it

## A point of the nut in a direction from its middle, `lip` further out.
static func skin(way: Vector3, lip := 0.0) -> Vector3:
	var at := MIDDLE + SIZE * way
	at.z += TIP * pow(maxf(way.z, 0.0), 9.0)
	return at + (way / SIZE).normalized() * lip


## Round an axis: `out` away from it, `turn` about it.
static func around(axis: Vector3, out: float, turn: float) -> Vector3:
	var side := axis.cross(Vector3.RIGHT if absf(axis.x) < 0.9 else Vector3.UP).normalized()
	return axis * cos(out) + (side * cos(turn) + side.cross(axis) * sin(turn)) * sin(out)


static func gaze() -> Vector3:
	return Vector3(0, sin(TILT), -cos(TILT))


## The same shape the belts of the Walnut are laid on: `a` round it, `t` down from the
## widest line to the keel.
static func bowl(a: float, t: float, lip := 0.0) -> Vector3:
	return skin(Vector3(cos(a) * cos(t), -sin(t), sin(a) * cos(t)), lip)


static func _rows(axis: Vector3, from: float, to: float, steps: int, lip := 0.0) -> Array:
	var rows: Array = []
	for i in steps + 1:
		var line: Array[Vector3] = []
		for j in ROUND:
			line.append(skin(around(axis, lerpf(from, to, float(i) / steps), TAU * j / ROUND), lip))
		rows.append(line)
	return rows


## A bent line of short tubes, round only at its two ends: a chain that costs little.
static func line(s: Soft, points: Array, r0: float, r1: float, c: Color, sides := 6) -> void:
	var last := points.size() - 1
	for i in last:
		s.limb(points[i], points[i + 1], lerpf(r0, r1, float(i) / last), lerpf(r0, r1, float(i + 1) / last), c, false, sides)
	s.ball(points[0], Vector3.ONE * r0, c, Basis.IDENTITY, 4)
	s.ball(points[last], Vector3.ONE * r1, c, Basis.IDENTITY, 4)


static func _bow(at: Transform3D, r: Vector2, from: float, to: float, steps := 7) -> Array:
	var out: Array = []
	for i in steps + 1:
		var a := lerpf(from, to, float(i) / steps)
		out.append(at * Vector3(cos(a) * r.x, sin(a) * r.y, 0))
	return out


static func _shell(s: Soft) -> void:
	var rows := _rows(gaze(), OPEN, PI - 0.0001, 14)
	s.sheet(rows, func(_i: int, _j: int) -> Color: return NUT, MIDDLE)
	# Pale streaks run from the nose to the tail, as they do on a real one.
	for i in s.verts.size():
		var at := s.verts[i] - MIDDLE
		var a := atan2(at.y / SIZE.y, at.x / SIZE.x)
		var streak := smoothstep(0.25, 0.95, 0.5 + 0.5 * sin(a * 8.0 + 0.9 * sin(a * 3.0)))
		var dim := s.cols[i].v / NUT.v                 # the inside stays a little darker
		s.cols[i] = NUT.lerp(PALE, 0.78 * streak).darkened(0.14 * smoothstep(0.1, -0.8, at.y)) * Color(dim, dim, dim, 1.0)


static func _bubble(s: Soft) -> void:
	s.sheet(_rows(gaze(), 0.0001, OPEN, 9, 0.02), func(_i: int, _j: int) -> Color: return Color.WHITE, MIDDLE, true, false)


## The pale round end of a hazelnut. Everybody can see it's a face.
static func _cap(s: Soft) -> void:
	var axis := Vector3(0, -0.16, -1).normalized()
	var rows: Array = []
	var fine := 54
	for i in 8:
		var line: Array[Vector3] = []
		for j in fine:
			var turn := TAU * j / fine
			var edge := 0.62 + 0.020 * sin(turn * 9.0)
			var way := around(axis, maxf(0.0001, edge * i / 7.0), turn)
			# It stops under the brass, like a face with a hat pulled over it.
			var over := OPEN + 0.01 - way.angle_to(gaze())
			if over > 0.0:
				way = way.rotated(gaze().cross(way).normalized(), over)
			line.append(skin(way, 0.028 * (1.0 - pow(i / 7.0, 4.0))))
		rows.append(line)
	s.sheet(rows, func(i: int, _j: int) -> Color: return CAP.darkened(0.07 if i == 6 else 0.0), MIDDLE, true, false)


static func _front(x: float, y: float, lip := 0.0) -> Vector3:
	var way := Vector3(x, y, -sqrt(maxf(0.01, 1.0 - x * x - y * y)))
	return skin(way, 0.028 + lip)


static func _eyes(s: Soft, look: String) -> void:
	for side: float in [-1.0, 1.0]:
		# A lamp sits all of it outside, or it shines into the cabin. A closed eye lies on the skin.
		var at := _front(0.30 * side, 0.02, 0.032 if look in ["open", "lit"] else 0.004)
		var turn := Basis.looking_at((at - MIDDLE).normalized() * Vector3(0.75, 0.6, 1.0))
		match look:
			"open":
				s.ball(at, Vector3(0.105, 0.125, 0.05), INK, turn, 7)
				s.ball(at + turn * Vector3(-0.032, 0.045, -0.042), Vector3(0.032, 0.036, 0.014), Color.WHITE, turn, 5)
				s.ball(at + turn * Vector3(0.034, -0.038, -0.044), Vector3(0.016, 0.018, 0.008), Color.WHITE, turn, 5)
			"lit":
				s.ball(at, Vector3(0.108, 0.128, 0.056), MeshKit.glow(WalnutModel.GOLD, 0.9), turn, 7)
				s.ball(at + turn * Vector3(-0.032, 0.045, -0.05), Vector3(0.034, 0.038, 0.014), MeshKit.glow(Color.WHITE, 0.9), turn, 5)
			"shut":
				line(s, _bow(Transform3D(turn, at + turn * Vector3(0, 0.02, -0.012)), Vector2(0.10, 0.065), PI, TAU), 0.017, 0.017, INK)
			"glad":
				line(s, _bow(Transform3D(turn, at + turn * Vector3(0, -0.035, -0.012)), Vector2(0.10, 0.095), 0.0, PI), 0.019, 0.019, INK)
		# A brass ring round each eye, so they still read as lamps.
		if look in ["open", "lit"]:
			s.ring(at, Vector2(0.116, 0.136), 0.0162, BRASS, turn * Basis(Vector3.RIGHT, PI / 2))


static func _fittings(s: Soft) -> void:
	# The brass edge the glass sits in.
	var last := skin(around(gaze(), OPEN, 0.0), 0.012)
	for j in range(1, ROUND + 1):
		var next := skin(around(gaze(), OPEN, TAU * j / ROUND), 0.012)
		s.limb(last, next, 0.034, 0.034, BRASS, false, 6)
		last = next
	# One rib over the top, thin enough to look past.
	for turn: float in [0.0, PI]:
		var rib: Array = []
		for j in 4:
			rib.append(skin(around(gaze(), OPEN - 0.10 * j, turn), 0.02))
		line(s, rib, 0.022, 0.006, BRASS)
	# Smile and cheeks.
	var points: Array = []
	for i in 7:
		var x := lerpf(-0.105, 0.105, i / 6.0)
		points.append(_front(x, -0.155 - 0.055 * (1.0 - pow(x / 0.105, 2.0)), 0.004))
	line(s, points, 0.0125, 0.0125, INK)
	for side: float in [-1.0, 1.0]:
		var at := _front(0.475 * side, -0.115)
		s.ball(at, Vector3(0.062, 0.042, 0.012), BLUSH, Basis.looking_at((at - MIDDLE) * Vector3(1.6, 1, 1)), 6)
	_husk(s)
	_inside(s)
	# A name board on its right side.
	s.ball(Vector3(0.715, 0.555, -0.07), Vector3(0.030, 0.088, 0.33), CAP, Basis.IDENTITY, 9)
	for z: float in [-0.36, 0.22]:
		s.ball(Vector3(0.735, 0.555, z), Vector3.ONE * 0.017, BRASS, Basis.IDENTITY, 5)
	# Somewhere for a friend to stand and hold on.
	for i in 3:
		line(s, [Vector3(-0.21, -0.12, 1.32 + 0.105 * i), Vector3(0.21, -0.12, 1.32 + 0.105 * i)], 0.052, 0.052, TWIG.lightened(0.07 * (i % 2)), 8)
	for side: float in [-1.0, 1.0]:
		line(s, [Vector3(0.16 * side, -0.15, 1.56), Vector3(0.16 * side, -0.20, 0.72)], 0.030, 0.034, BRASS, 7)
	var hoop: Array = []
	for i in 11:
		var a := PI * i / 10.0
		hoop.append(Vector3(cos(a) * 0.34, 0.23 + sin(a) * 0.05, 0.84 + 0.31 * sin(a)))
	line(s, hoop, 0.026, 0.026, BRASS, 7)
	line(s, hoop.slice(3, 8), 0.034, 0.034, WalnutModel.LINEN, 7)
	# A hollow stalk to breathe through, with one small leaf.
	var stalk := [Vector3(0.15, 1.06, 0.50), Vector3(0.16, 1.22, 0.50), STACK]
	line(s, stalk, 0.045, 0.034, TWIG, 7)
	s.ring(STACK, Vector2(0.036, 0.036), 0.012, TWIG.lightened(0.2))
	s.drop(Vector3(0.16, 1.24, 0.51), Vector3(0.20, 1.34, 0.72), 0.060, 0.014, HUSK.lightened(0.08), true, Vector3(0.1, 1, -0.3))
	s.ring(RING, Vector2(0.055, 0.055), 0.017, BRASS, Basis(Vector3.RIGHT, PI / 2))
	s.ball(RING - Vector3.UP * 0.055, Vector3(0.05, 0.022, 0.05), BRASS, Basis.IDENTITY, 6)


## The frilled green leaves a hazelnut grows in, round its tail.
static func _husk(s: Soft) -> void:
	for i in 11:
		var turn := TAU * i / 11.0 + 0.14
		var up := around(Vector3.BACK, 0.8, turn).y
		if up < -0.30:
			continue                     # the step, the twirl and the pot are down there
		# Behind the hood the leaves lie flat, so a friend's face has room.
		var flare := 0.11 if up < 0.36 else 0.012
		var long := 0.80 + 0.13 * sin(i * 2.4)
		var rows: Array = []
		var steps := 11
		for r in steps + 1:
			var t := float(r) / steps
			var wide := 0.35 * pow(sin(PI * clampf(0.12 + 0.88 * t, 0.0, 1.0)), 0.62) * (1.0 - 0.10 * (r % 2) * t)
			var line: Array[Vector3] = []
			for j in 5:
				var across := (j - 2) / 2.0
				var out := 0.10 + long * t
				# The tips curl away from the shell, the middle has a soft fold.
				var lip := 0.030 + flare * t * t * t + 0.022 * across * across + 0.012 * (i % 2)
				line.append(skin(around(Vector3.BACK, out, turn + across * wide / maxf(0.42, sin(out))), lip))
			rows.append(line)
		s.sheet(rows, func(r: int, j: int) -> Color:
			return HUSK.lightened(0.14 if j in [1, 2] else 0.03).darkened(0.05 * (i % 2)).lerp(Color("c8d071"), 0.60 * smoothstep(5.0, 11.0, float(r))), MIDDLE, false, true)
	s.ball(skin(Vector3.BACK, -0.02), Vector3(0.10, 0.10, 0.09), TWIG, Basis.IDENTITY, 7)


static func _inside(s: Soft) -> void:
	# A cushion with a back, a little dashboard, a tiller like a bent twig and one gauge.
	s.ball(Vector3(0, 0.10, 0.02), Vector3(0.52, 0.10, 0.60), TWIG.darkened(0.12), Basis.IDENTITY, 9)
	s.ball(Vector3(0, 0.20, 0.06), Vector3(0.27, 0.09, 0.26), Color("d9725a"), Basis.IDENTITY, 8)
	s.ball(Vector3(0, 0.44, 0.34), Vector3(0.26, 0.26, 0.09), Color("d9725a"), Basis(Vector3.RIGHT, 0.12), 8)
	s.ball(Vector3(0, 0.44, 0.27), Vector3(0.028, 0.028, 0.02), WalnutModel.LINEN, Basis.IDENTITY, 5)
	s.ball(Vector3(0, 0.36, -0.60), Vector3(0.42, 0.13, 0.15), TWIG, Basis.IDENTITY, 9)
	line(s, [Vector3(0, 0.40, -0.50), Vector3(0, 0.44, -0.43), Vector3(0, 0.46, -0.37)], 0.022, 0.020, COPPER)
	s.ring(Vector3(0, 0.46, -0.36), Vector2(0.115, 0.115), 0.021, TWIG.darkened(0.25), Basis(Vector3.RIGHT, 1.1))
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var turn := Basis(Vector3.RIGHT, 1.1)
		s.limb(Vector3(0, 0.46, -0.36), Vector3(0, 0.46, -0.36) + turn * Vector3(cos(a), 0, sin(a)) * 0.112, 0.011, 0.011, COPPER, false, 6)
	var dial := Basis(Vector3.RIGHT, -0.35)
	s.ball(Vector3(0.24, 0.47, -0.545), Vector3(0.072, 0.072, 0.03), BRASS, dial, 8)
	s.ball(Vector3(0.24, 0.475, -0.525), Vector3(0.056, 0.056, 0.02), WalnutModel.LINEN, dial, 8)
	s.limb(Vector3(0.24, 0.475, -0.502), Vector3(0.265, 0.505, -0.50), 0.006, 0.004, Color("c65a48"), true, 5)
	# A daisy in a thimble.
	s.limb(Vector3(-0.25, 0.44, -0.56), Vector3(-0.25, 0.51, -0.56), 0.030, 0.036, BRASS, true, 9)
	s.limb(Vector3(-0.25, 0.50, -0.56), Vector3(-0.27, 0.62, -0.54), 0.007, 0.006, HUSK, false, 5)
	s.flower(Vector3(-0.27, 0.635, -0.535), 0.042, Color("fbf8f0"), Color("f0b945"), Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.4))


## A hazel leaf for a paddle: round, with a saw edge and light veins.
static func _fin(s: Soft, side: float) -> void:
	var rows: Array = []
	var steps := 10
	for i in steps + 1:
		var t := float(i) / steps
		var wide := 0.255 * pow(sin(PI * pow(clampf(0.03 + 0.97 * t, 0.0, 1.0), 0.86)), 0.66) + 0.016 * (i % 2)
		if i == steps:
			wide = 0.006
		var line: Array[Vector3] = []
		for j in 7:
			var across := (j - 3) / 3.0
			line.append(Vector3(side * (0.02 + 0.62 * t), -0.10 * t * t - 0.035 * absf(across) + 0.03 * sin(t * PI), across * wide + 0.05 * t))
		rows.append(line)
	s.sheet(rows, func(_i: int, j: int) -> Color: return _leaf_tone.lightened(0.14 - 0.045 * absf(j - 2.5)), Vector3(0.3 * side, -1.0, 0), false, true)
	s.limb(Vector3(-0.03 * side, 0, 0), Vector3(0.56 * side, -0.075, 0.045), 0.026, 0.008, Color("c9cf7a"), true, 7)
	for i in [2, 4, 6]:                                # side veins, each out to a tooth of the edge
		for j: int in [0, 6]:
			var to: Vector3 = rows[i + 2][j].lerp(rows[i + 2][3], 0.12)
			var by: Vector3 = rows[i + 1][5 if j else 1].lerp(rows[i + 1][4 if j else 2], 0.5)
			s.limb(rows[i][3], by, 0.010, 0.008, Color("b9cf78"), false, 5)
			s.limb(by, to, 0.008, 0.004, Color("b9cf78"), false, 5)
	s.ball(Vector3.ZERO, Vector3(0.085, 0.085, 0.10), BRASS, Basis.IDENTITY, 8)


static func _scuffs(s: Soft) -> void:
	for side: float in [0.0, PI]:
		for i in 5:
			var a := side + (i - 2.0) * 0.17
			var t := 0.30 + 0.13 * (i % 3)
			s.limb(bowl(a, t, 0.004), bowl(a + 0.13, t + 0.05, 0.004), 0.011, 0.005, PALE.lightened(0.15), true, 5)


# ------------------------------------------------------------------ how it moves

## Leaves that paddle, eyes that blink, and a body that leans into what it does.
static func looks(ship: Ship, model: Dictionary, body: Node3D, delta: float, near: bool, going: float, fold: float) -> void:
	if not near:
		return
	var water := ship.waterline(ship.global_position)
	var high := ship.global_position.y - water
	var afloat := ship.berth == Ship.Berth.FREE and high > -0.9 and high < 0.3
	var ahead := -(ship.basis.inverse() * ship.motion).z
	var climb := atan2(ship.motion.y, maxf(absf(ahead), 2.2)) * 0.62 * signf(ahead + 0.8)
	var soft := 1.0 - exp(-7.0 * delta)
	var tilt := ship._on_waves(delta, afloat, 0.6, 0.5, 5.6, 0.34)
	body.rotation.x = lerpf(body.rotation.x, climb + sin(Ocean.clock * 1.9 + ship.id) * 0.05 * float(afloat) + 0.05 * going + tilt.x, soft)
	body.rotation.z = lerpf(body.rotation.z, ship.spin * 0.20 + sin(Ocean.clock * 1.6 + ship.id * 2.0) * 0.06 * float(afloat) + tilt.y, soft)
	# On its branch it swings a little, from the ring it hangs by.
	var hung := float(ship.berth == Ship.Berth.HELD and ship.hangs)
	if hung > 0.0:
		body.rotation.x = sin(Ocean.clock * 1.1 + ship.id) * 0.022
		body.rotation.z = sin(Ocean.clock * 0.83 + ship.id * 1.7) * 0.040
	body.position = (RING - body.basis * RING) * hung
	ship._paddle += delta * (2.4 + 9.0 * going)
	for i in 2:
		var fin: MeshInstance3D = model.fins[i]
		var side := -1.0 if i == 0 else 1.0
		# In a tight turn the inside leaf holds still and the outside one pulls.
		var pull := clampf(1.0 + side * ship.spin * 0.45, 0.25, 1.7)
		var stroke := sin(ship._paddle + side * 0.2) * (0.10 + 0.50 * going) * pull
		fin.rotation.z = side * lerpf(-stroke - 0.10, 1.30, fold)
		fin.rotation.y = side * lerpf(cos(ship._paddle) * (0.08 + 0.30 * going), -0.3, fold)
	_face(ship, model)


static func _face(ship: Ship, model: Dictionary) -> void:
	var look := "open"
	var beat := fposmod(Ocean.clock + ship.id * 1.7, 5.3)
	var kick := ship.motion.length() > ship.top_speed(true) + 0.6 or ship.aloft
	var me := ship.yard.world.me
	if ship.berth in [Ship.Berth.HELD, Ship.Berth.BUILDING, Ship.Berth.HUNG] and not ship.occupied() and (me == null or me.eye().distance_to(ship.global_position) > 3.6):
		look = "shut"                    # asleep at home, until you stand in front of it
	elif beat < 0.13 or beat > 0.42 and beat < 0.52:
		look = "shut"
	elif kick:
		look = "glad"
	elif ship.lamp:
		look = "lit"
	for each: String in model.eyes:
		model.eyes[each].visible = each == look and ship.berth != Ship.Berth.BUILDING
