class_name GreenhouseLooks
## The greenhouse: chubby white frames, pale green glass that catches the light, two
## wooden beds, a pot shelf and a watering can. The frame is one cached mesh; the glass is
## another with its own shader, so a whole row of greenhouses costs no script work.

const WHITE := Color("fbf7ee")
const CREAM := Color("efe5cf")
const SAGE := Color("9fc39a")
const WOOD := Color("b77a4b")
const SOIL := Color("6a4a35")
const POT := Color("cf7a4f")
const LEAF := Color("6fb055")
const BRASS := Color("e9b85a")
const CAN := Color("6cb6b0")
const SKIRT := 0.34              # top of the low painted skirt the glass stands on
const RIBS := [-1.47, -0.74, 0.0, 0.74, 1.47]
const ARCH_STEPS := 12

static var _meshes := {}
static var _glass_mat: ShaderMaterial


static func build(k: MeshKit, kind: String) -> bool:
	match kind:
		"greenhouse":
			_frame(k)
			_beds(k)
			_shelf(k)
		"greenhouse_door":
			_door(k)
		_:
			return false
	return true


## For the hammer's list and the ghost: the frame with its glass drawn solid.
static func sample() -> ArrayMesh:
	if not _meshes.has("sample"):
		var k := MeshKit.new()
		build(k, "greenhouse")
		var door := MeshKit.new()
		_door(door)
		for i in door.verts.size():
			k.verts.append(door.verts[i] + Vector3(-Greenhouse.DOOR_HALF, 0, -Greenhouse.HALF_L))
		k.norms.append_array(door.norms)
		k.cols.append_array(door.cols)
		var pane := MeshKit.new()
		_panes(pane, false)
		for i in pane.cols.size():
			pane.cols[i] = Color("d9f2e2")
		k.verts.append_array(pane.verts)
		k.norms.append_array(pane.norms)
		k.cols.append_array(pane.cols)
		_meshes["sample"] = k.commit()
	return _meshes["sample"]


static func glass(door: bool) -> ArrayMesh:
	var key := "glass_door" if door else "glass"
	if not _meshes.has(key):
		var k := MeshKit.new()
		if door:
			_door_panes(k)
		else:
			_panes(k, true)
		_meshes[key] = k.commit()
	return _meshes[key]


static func glass_material() -> ShaderMaterial:
	if _glass_mat == null:
		_glass_mat = ShaderMaterial.new()
		_glass_mat.shader = preload("res://shaders/greenhouse_glass.gdshader")
	return _glass_mat


## The arch over the beds: `a` 0 at the right eave, PI at the left.
static func arch(a: float, grow := 0.0) -> Vector2:
	return Vector2((Greenhouse.HALF_W - 0.02 + grow) * cos(a), Greenhouse.EAVE + (Greenhouse.RIDGE - Greenhouse.EAVE + grow) * sin(a))


static func _merge(k: MeshKit, soft: Soft) -> void:
	k.verts.append_array(soft.verts)
	k.norms.append_array(soft.norms)
	k.cols.append_array(soft.cols)


static func _frame(k: MeshKit) -> void:
	var w := Greenhouse.HALF_W - 0.02
	var l := Greenhouse.HALF_L - 0.03
	var s := Soft.new()
	# A low painted skirt all round, with a fat rounded lip, open at the door.
	for side: float in [-1.0, 1.0]:
		Homely._soft(k, Vector3(side * w, SKIRT * 0.5, 0), Vector3(0.12, SKIRT, l * 2.0), 0.05, SAGE)
		s.limb(Vector3(side * w, SKIRT, -l), Vector3(side * w, SKIRT, l), 0.07, 0.07, CREAM, true, 10)
	Homely._soft(k, Vector3(0, SKIRT * 0.5, l), Vector3(w * 2.0, SKIRT, 0.12), 0.05, SAGE)
	s.limb(Vector3(-w, SKIRT, l), Vector3(w, SKIRT, l), 0.07, 0.07, CREAM, false, 10)
	var door := Greenhouse.DOOR_HALF + 0.04
	for side: float in [-1.0, 1.0]:
		var mid := (w + door) * 0.5
		Homely._soft(k, Vector3(side * mid, SKIRT * 0.5, -l), Vector3(w - door, SKIRT, 0.12), 0.05, SAGE)
		s.limb(Vector3(side * door, SKIRT, -l), Vector3(side * w, SKIRT, -l), 0.07, 0.07, CREAM, true, 10)
	# Corner posts and the mullions between the side panes.
	for x: float in [-w, w]:
		for z: float in RIBS:
			var r := 0.062 if absf(z) > 1.0 else 0.042
			s.limb(Vector3(x, 0.02 if absf(z) > 1.0 else SKIRT, z), Vector3(x, Greenhouse.EAVE, z), r, r, WHITE, false, 10)
		s.limb(Vector3(x, Greenhouse.EAVE, -l), Vector3(x, Greenhouse.EAVE, l), 0.05, 0.05, WHITE, true, 10)
		s.limb(Vector3(x, 0.92, -l), Vector3(x, 0.92, l), 0.026, 0.026, WHITE, false, 8)
	# Arched ribs over the top, and purlins running along them.
	for z: float in RIBS:
		var r := 0.058 if absf(z) > 1.0 else 0.042
		var points: Array = []
		var radii: Array = []
		for i in ARCH_STEPS + 1:
			var p := arch(PI * i / ARCH_STEPS)
			points.append(Vector3(p.x, p.y, z))
			radii.append(r)
		s.chain(points, radii, func(_i: int) -> Color: return WHITE)
	for a: float in [PI * 0.25, PI * 0.5, PI * 0.75]:
		var p := arch(a)
		s.limb(Vector3(p.x, p.y, -l), Vector3(p.x, p.y, l), 0.036 if a != PI * 0.5 else 0.05, 0.036 if a != PI * 0.5 else 0.05, WHITE, false, 8)
	# The ends: posts beside the door and a round top over it, a little rose window at the back.
	var top := Greenhouse.EAVE
	for x: float in [-door, door]:
		s.limb(Vector3(x, 0.0, -l), Vector3(x, top, -l), 0.05, 0.05, WHITE, false, 10)
	var ring: Array = []
	var ring_r: Array = []
	for i in 9:
		var a := PI * i / 8.0
		ring.append(Vector3(cos(a) * door, top + sin(a) * door, -l))
		ring_r.append(0.05)
	s.chain(ring, ring_r, func(_i: int) -> Color: return WHITE)
	s.limb(Vector3(0, top + door, -l), Vector3(0, Greenhouse.RIDGE, -l), 0.036, 0.036, WHITE, false, 8)
	for x: float in [-0.56, 0.56]:
		s.limb(Vector3(x, SKIRT, l), Vector3(x, arch(acos(x / w)).y, l), 0.036, 0.036, WHITE, false, 8)
	s.ring(Vector3(0, 1.86, l + 0.01), Vector2(0.17, 0.17), 0.03, WHITE, Basis(Vector3.RIGHT, PI / 2))
	s.limb(Vector3(-w, top, l), Vector3(w, top, l), 0.036, 0.036, WHITE, false, 8)
	s.limb(Vector3(-w, top, -l), Vector3(-door, top, -l), 0.036, 0.036, WHITE, false, 8)
	s.limb(Vector3(door, top, -l), Vector3(w, top, -l), 0.036, 0.036, WHITE, false, 8)
	# A little finial at each end of the ridge, and a doorstep.
	for z: float in [-l, l]:
		var foot := Vector3(0, Greenhouse.RIDGE + 0.04, z)
		s.limb(foot, foot + Vector3(0, 0.1, 0), 0.03, 0.022, WHITE, false, 8)
		s.ball(foot + Vector3(0, 0.12, 0), Vector3(0.058, 0.058, 0.058), BRASS, Basis.IDENTITY, 8)
		s.ball(foot + Vector3(0, 0.19, 0), Vector3(0.026, 0.034, 0.026), BRASS.lightened(0.15), Basis.IDENTITY, 6)
	s.ball(Vector3(0, 0.03, -l - 0.24), Vector3(0.44, 0.05, 0.2), Color("c9bfae"), Basis.IDENTITY, 8)
	# Round stepping stones down the path; the ground it stands on shows between them.
	for i in 5:
		s.ball(Vector3(0.07 * (i % 2) - 0.035, 0.035, -1.12 + i * 0.5), Vector3(0.23, 0.045, 0.19), Color("e4dccb").darkened(0.06 * (i % 2)), Basis(Vector3.UP, i * 0.7), 8)
	_merge(k, s)


static func _beds(k: MeshKit) -> void:
	var s := Soft.new()
	var from := Greenhouse.BED_FROM
	var to := Greenhouse.BED_TO
	var mid := (from + to) * 0.5
	var long := to - from
	var half := Greenhouse.BED_W * 0.5
	for side: float in [-1.0, 1.0]:
		var x := side * Greenhouse.BED_X
		Homely._soft(k, Vector3(x, 0.2, mid), Vector3(Greenhouse.BED_W - 0.06, 0.4, long - 0.04), 0.06, WOOD.darkened(0.25))
		# Stacked round logs make the sides, like the planter.
		for i in 3:
			var y := 0.1 + i * 0.13
			var c := WOOD.lightened(0.05 * i)
			for e: float in [-half, half]:
				s.limb(Vector3(x + e, y, from), Vector3(x + e, y, to), 0.066, 0.066, c, false, 10)
			for e: float in [from, to]:
				s.limb(Vector3(x - half, y, e), Vector3(x + half, y, e), 0.064, 0.064, c.darkened(0.04), false, 10)
		for e: float in [-half, half]:
			for z: float in [from, to]:
				s.ball(Vector3(x + e, 0.46, z), Vector3(0.075, 0.07, 0.075), Color("d9a66f"), Basis.IDENTITY, 6)
		# Dark earth between the places, the places draw their own.
		Homely._soft(k, Vector3(x, 0.39, mid), Vector3(Greenhouse.BED_W - 0.1, 0.04, long - 0.1), 0.02, SOIL)
	_merge(k, s)


static func _shelf(k: MeshKit) -> void:
	var s := Soft.new()
	var back := Greenhouse.HALF_L - 0.25
	for y: float in [0.5, 0.88]:
		Homely._soft(k, Vector3(0, y, back + (0.03 if y > 0.6 else 0.0)), Vector3(1.3, 0.05, 0.26 if y > 0.6 else 0.32), 0.02, WHITE.darkened(0.04))
	for x: float in [-0.62, 0.62]:
		for z: float in [back - 0.13, back + 0.13]:
			s.limb(Vector3(x, 0.0, z), Vector3(x, 0.9, z), 0.025, 0.025, WHITE, false, 8)
	# Pots with seedlings and a little flower.
	var pots := [[-0.48, 0.88, 0], [-0.18, 0.88, 1], [0.16, 0.88, 2], [0.46, 0.88, 0], [-0.4, 0.5, 2], [-0.08, 0.5, 1]]
	for i in pots.size():
		var at := Vector3(pots[i][0], pots[i][1] + 0.025, back + 0.02)
		_pot(s, at, 0.085 + 0.01 * (i % 2), pots[i][2], i)
	_can(s, Vector3(0.38, 0.525, back - 0.02))
	_merge(k, s)


static func _pot(s: Soft, at: Vector3, r: float, plant: int, i: int) -> void:
	var c := POT.lightened(0.05 * (i % 3))
	s.limb(at, at + Vector3(0, r * 1.25, 0), r * 0.74, r, c, false, 12)
	s.ball(at, Vector3(r * 0.74, r * 0.2, r * 0.74), c.darkened(0.08), Basis.IDENTITY, 6)
	s.ring(at + Vector3(0, r * 1.25, 0), Vector2(r * 1.04, r * 1.04), r * 0.2, c.lightened(0.08))
	var soil := at + Vector3(0, r * 1.15, 0)
	s.ball(soil, Vector3(r * 0.88, r * 0.14, r * 0.88), SOIL, Basis.IDENTITY, 6)
	match plant:
		0:
			for j in 3:
				var a := j * TAU / 3.0 + i
				s.drop(soil, soil + Vector3(cos(a) * 0.07, 0.11, sin(a) * 0.07), 0.05, 0.016, LEAF.lightened(0.05 * j), true, Vector3.UP)
		1:
			s.limb(soil, soil + Vector3(0, 0.16, 0), 0.008, 0.008, LEAF.darkened(0.2), false, 5)
			for j in 2:
				var a := j * PI + i
				s.drop(soil + Vector3(0, 0.07, 0), soil + Vector3(cos(a) * 0.08, 0.13, sin(a) * 0.08), 0.045, 0.014, LEAF, true, Vector3.UP)
			s.flower(soil + Vector3(0, 0.17, 0.0), 0.05, Color("f6a6b8"), Color("ffd66e"), Basis(Vector3.RIGHT, -1.1))
		2:
			for j in 5:
				var a := j * TAU / 5.0 + i
				s.drop(soil, soil + Vector3(cos(a) * 0.05, 0.14, sin(a) * 0.05), 0.03, 0.012, LEAF.darkened(0.1 * (j % 2)), false, Vector3.UP)


## A round little watering can.
static func _can(s: Soft, at: Vector3) -> void:
	s.ball(at + Vector3(0, 0.1, 0), Vector3(0.1, 0.095, 0.085), CAN, Basis.IDENTITY, 10)
	s.ring(at + Vector3(0, 0.17, 0), Vector2(0.06, 0.05), 0.012, CAN.darkened(0.1))
	s.limb(at + Vector3(0.07, 0.08, 0), at + Vector3(0.2, 0.2, 0), 0.018, 0.012, CAN.darkened(0.06), false, 8)
	s.ball(at + Vector3(0.21, 0.21, 0), Vector3(0.026, 0.026, 0.026), CAN.lightened(0.1), Basis.IDENTITY, 6)
	var handle: Array = []
	var radii: Array = []
	for i in 7:
		var a := PI * i / 6.0
		handle.append(at + Vector3(-0.07 + cos(a) * 0.06 - 0.03, 0.12 + sin(a) * 0.08, 0))
		radii.append(0.013)
	s.chain(handle, radii, func(_i: int) -> Color: return CAN.darkened(0.12))


## The door, from its hinge at the left of the doorway: a round top and a kick board.
static func _door(k: MeshKit) -> void:
	var s := Soft.new()
	var wide := Greenhouse.DOOR_HALF * 2.0 - 0.06
	var mid := wide * 0.5 + 0.03
	var top := Greenhouse.EAVE
	for x: float in [0.04, wide + 0.02]:
		s.limb(Vector3(x, 0.04, 0), Vector3(x, top, 0), 0.034, 0.034, WHITE, false, 8)
	var round_: Array = []
	var radii: Array = []
	for i in 9:
		var a := PI * i / 8.0
		round_.append(Vector3(mid + cos(a) * (wide * 0.5 - 0.01), top + sin(a) * (wide * 0.5 - 0.01), 0))
		radii.append(0.034)
	s.chain(round_, radii, func(_i: int) -> Color: return WHITE)
	for y: float in [0.04, 0.52, 1.0]:
		s.limb(Vector3(0.04, y, 0), Vector3(wide + 0.02, y, 0), 0.03, 0.03, WHITE, false, 8)
	Homely._soft(k, Vector3(mid, 0.28, 0), Vector3(wide - 0.06, 0.44, 0.05), 0.02, SAGE)
	s.ball(Vector3(wide - 0.08, 0.92, -0.05), Vector3(0.035, 0.035, 0.035), BRASS, Basis.IDENTITY, 6)
	s.ball(Vector3(wide - 0.08, 0.92, 0.05), Vector3(0.035, 0.035, 0.035), BRASS, Basis.IDENTITY, 6)
	_merge(k, s)


static func _door_panes(k: MeshKit) -> void:
	var wide := Greenhouse.DOOR_HALF * 2.0 - 0.06
	var mid := wide * 0.5 + 0.03
	var top := Greenhouse.EAVE
	var inside := Vector3(mid, 1.0, 1.0)
	k.quad_out(Vector3(0.05, 0.52, 0), Vector3(wide + 0.01, 0.52, 0), Vector3(wide + 0.01, top, 0), Vector3(0.05, top, 0), Color.WHITE, inside)
	for i in 8:
		var a := PI * i / 8.0
		var b := PI * (i + 1) / 8.0
		var r := wide * 0.5 - 0.02
		k.tri_out(Vector3(mid, top, 0), Vector3(mid + cos(a) * r, top + sin(a) * r, 0), Vector3(mid + cos(b) * r, top + sin(b) * r, 0), Color.WHITE, inside)


## Every pane of glass in one mesh. `tint` colours them for the shader: green on the
## sides, a little paler on the roof.
static func _panes(k: MeshKit, tint: bool) -> void:
	var w := Greenhouse.HALF_W - 0.02
	var l := Greenhouse.HALF_L - 0.03
	var wall := Color("cfeedd") if tint else Color.WHITE
	var roof := Color("e2f7ea") if tint else Color.WHITE
	var middle := Vector3(0, 1.0, 0)
	for side: float in [-1.0, 1.0]:
		k.quad_out(Vector3(side * w, SKIRT, -l), Vector3(side * w, SKIRT, l), Vector3(side * w, Greenhouse.EAVE, l), Vector3(side * w, Greenhouse.EAVE, -l), wall, middle)
	for i in ARCH_STEPS:
		var a := arch(PI * i / ARCH_STEPS)
		var b := arch(PI * (i + 1) / ARCH_STEPS)
		k.quad_out(Vector3(a.x, a.y, -l), Vector3(b.x, b.y, -l), Vector3(b.x, b.y, l), Vector3(a.x, a.y, l), roof, middle)
	# The back: a wall of glass with the arch over it.
	k.quad_out(Vector3(-w, SKIRT, l), Vector3(w, SKIRT, l), Vector3(w, Greenhouse.EAVE, l), Vector3(-w, Greenhouse.EAVE, l), wall, middle)
	var crown := Vector3(0, Greenhouse.EAVE, l)
	for i in ARCH_STEPS:
		var a := arch(PI * i / ARCH_STEPS)
		var b := arch(PI * (i + 1) / ARCH_STEPS)
		k.tri_out(crown, Vector3(a.x, a.y, l), Vector3(b.x, b.y, l), wall, middle)
	# The front: glass beside the doorway, and between the arch and the round door top.
	var door := Greenhouse.DOOR_HALF + 0.04
	for side: float in [-1.0, 1.0]:
		k.quad_out(Vector3(side * door, SKIRT, -l), Vector3(side * w, SKIRT, -l), Vector3(side * w, Greenhouse.EAVE, -l), Vector3(side * door, Greenhouse.EAVE, -l), wall, middle)
	for i in ARCH_STEPS:
		var a := PI * i / ARCH_STEPS
		var b := PI * (i + 1) / ARCH_STEPS
		var oa := arch(a)
		var ob := arch(b)
		var ia := Vector2(cos(a) * door, Greenhouse.EAVE + sin(a) * door)
		var ib := Vector2(cos(b) * door, Greenhouse.EAVE + sin(b) * door)
		k.quad_out(Vector3(oa.x, oa.y, -l), Vector3(ob.x, ob.y, -l), Vector3(ib.x, ib.y, -l), Vector3(ia.x, ia.y, -l), wall, middle)


## The solid parts, the warm beds you can aim at, and the door on its hinge.
static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var w := Greenhouse.HALF_W - 0.02
	var l := Greenhouse.HALF_L - 0.03
	var tall := Greenhouse.EAVE
	for side: float in [-1.0, 1.0]:
		base._block(body, Vector3(side * w, tall * 0.5, 0), Vector3(0.1, tall, l * 2.0))
		var mid := (w + Greenhouse.DOOR_HALF + 0.04) * 0.5
		base._block(body, Vector3(side * mid, tall * 0.5, -l), Vector3(w - Greenhouse.DOOR_HALF - 0.04, tall, 0.1))
		# The arched roof as four slabs on each side.
		for i in 4:
			var a := arch(PI * 0.5 * (i / 4.0 if side > 0.0 else 1.0 + i / 4.0))
			var b := arch(PI * 0.5 * ((i + 1) / 4.0 if side > 0.0 else 1.0 + (i + 1) / 4.0))
			var along := Vector3(b.x - a.x, b.y - a.y, 0)
			var turn := Basis(Vector3.BACK, atan2(along.y, along.x))
			base._block(body, Vector3((a.x + b.x) * 0.5, (a.y + b.y) * 0.5, 0), Vector3(along.length() + 0.04, 0.08, l * 2.0), turn)
	base._block(body, Vector3(0, tall * 0.5, l), Vector3(w * 2.0, tall, 0.1))
	base._block(body, Vector3(0, (Greenhouse.RIDGE + tall + Greenhouse.DOOR_HALF) * 0.5, -l), Vector3(w * 2.0, Greenhouse.RIDGE - tall - Greenhouse.DOOR_HALF, 0.1))
	base._block(body, Vector3(0, 0.45, Greenhouse.HALF_L - 0.25), Vector3(1.3, 0.9, 0.34))
	# The beds have their own body, so aiming at glass never plants through it.
	var beds := StaticBody3D.new()
	beds.set_meta("piece", p.id)
	beds.set_meta("greenhouse_bed", true)
	root.add_child(beds)
	for side: float in [-1.0, 1.0]:
		base._block(beds, Vector3(side * Greenhouse.BED_X, Greenhouse.BED_TOP * 0.5, (Greenhouse.BED_FROM + Greenhouse.BED_TO) * 0.5), Vector3(Greenhouse.BED_W, Greenhouse.BED_TOP, Greenhouse.BED_TO - Greenhouse.BED_FROM))
	var panes := base._mesh(root, glass(false), glass_material())
	panes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Settings.draw_until(panes, 140.0)
	var hinge := StaticBody3D.new()
	hinge.set_meta("piece", p.id)
	hinge.position = Vector3(-Greenhouse.DOOR_HALF, 0, -l)
	root.add_child(hinge)
	base._mesh(hinge, Pieces.plain("greenhouse_door"))
	var door_glass := base._mesh(hinge, glass(true), glass_material())
	door_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	base._block(hinge, Vector3(Greenhouse.DOOR_HALF, 0.95, 0), Vector3(Greenhouse.DOOR_HALF * 2.0, 1.9, 0.08))
	hinge.rotation.y = open_angle(p.data.get("open", false))
	p.parts["leaf"] = hinge


static func open_angle(open: bool) -> float:
	return 2.25 if open else 0.0


## Swings the door when it opens or closes.
static func dress(p: Base.Piece, was: Dictionary) -> void:
	var leaf: Node3D = p.parts.get("leaf")
	if leaf == null:
		return
	var open: bool = p.data.get("open", false)
	if was.get("open", open) != open:
		Sfx.play_at("door", p.node.global_position + Vector3.UP, -3.0, 1.15 if open else 1.0)
	leaf.create_tween().tween_property(leaf, "rotation:y", open_angle(open), 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
