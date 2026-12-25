class_name CocoDock
extends RefCounted
## Where the Coconut lives: two bent palms with a rope sling between them, a walkway behind
## and a narrow jetty along one side, so you can go and look it in the face.

const KIND := "coconut_dock"
const BERTH_OUT := 4.75            # the ship's middle, out from the middle of the dock cell
const JETTY := -4.36
const REACH := 8.6                 # how far out the jetty runs
const LANE := 14.6                 # where the ship lines up before it comes in
const SLIP := Vector2(BERTH_OUT - 0.6, BERTH_OUT + 4.6)
const CONSOLE := Vector3(2.15, 0, -1.16)
const SEA := -Pieces.DATUM         # the waterline, from the boards
const LOW := -2.1                  # legs end here in the menu, and go on down in the sea
const DEEP := 3.75                 # metres of water it takes, feet and all
const PALM_Z := BERTH_OUT + 0.30
const TRUNK := Color("b98d5c")
const LEAF := Color("6fa84a")
const HONEY := Color("e4b982")
const PINE := Color("ad7951")
const BEAM := Color("765139")
const ROPE := Color("e2c597")

const IDEAS := {
	"coconut": {"name": "Coconut submarine", "about": "A big slow submarine with a room to live in", "price": 1800, "needs": "walnut", "branch": "Under water", "card": Vector2i(0, 4), "pieces": [KIND],
		"tip": "Build a Coconut dock on deep water beside a floor or the far end of the pier"},
}
const PIECES := {
	KIND: {"name": "Coconut dock", "tab": "Docks", "slot": "volume", "cost": {"plank": 24, "wood": 8, "rope": 10},
		"about": "Build and tie up the Coconut, a submarine to live in. Needs deep open water three cells out and one to each side"},
}

static var _crown: ArrayMesh
static var _below: ArrayMesh


static func _bend(side: float) -> Array:
	return [Vector3(side * 3.72, LOW, PALM_Z), Vector3(side * 3.90, -0.4, PALM_Z), Vector3(side * 3.96, 0.8, PALM_Z),
		Vector3(side * 3.86, 1.8, PALM_Z), Vector3(side * 3.62, 2.7, PALM_Z), Vector3(side * 3.26, 3.4, PALM_Z)]


## As it's shown in the menu and before it's placed: with its leaves, without what's under water.
static func model(k: MeshKit) -> void:
	_above(k)
	for side: float in [-1.0, 1.0]:
		_leaves(k, _bend(side)[-1])


static func _leaves(k: MeshKit, at: Vector3) -> void:
	CocoModel._tone = LEAF
	var s := Soft.new()
	CocoModel._leaf(s, 1.9, 0.36, 0.95)
	CocoModel._tone = CocoModel.LEAF
	for i in 8:
		var turn := Transform3D(Basis(Vector3.UP, TAU * i / 8.0 + 0.2 * (i % 3)) * Basis(Vector3.RIGHT, -0.34 - 0.16 * (i % 2)), at)
		k.verts.append_array(turn * s.verts)
		k.norms.append_array(Transform3D(turn.basis, Vector3.ZERO) * s.norms)
		k.cols.append_array(s.cols)


static func _above(k: MeshKit) -> void:
	var s := Soft.new()
	# The walkway across the back.
	var wide := 9.0
	for i in 21:
		var x := -4.5 + (i + 0.5) * wide / 21.0
		k.box(Vector3(x, -0.075, -1.37), Vector3(wide / 21.0 - 0.02, 0.15, 0.30), HONEY.darkened(0.04 * (i % 3)))
	k.box(Vector3(0, -0.25, -1.38), Vector3(8.8, 0.2, 0.18), BEAM)
	for x: float in [-2.2, 0.0, 2.2, 4.3]:
		s.limb(Vector3(x, LOW, -1.38), Vector3(x, -0.12, -1.38), 0.11, 0.10, BEAM, false, 9)
	# The jetty.
	var length := REACH + 1.2
	var boards := int(length / 0.42)
	for i in boards:
		var z := -1.2 + (i + 0.5) * length / boards
		k.box(Vector3(JETTY, -0.075, z), Vector3(0.66, 0.15, length / boards - 0.02), PINE.lightened(0.14 + 0.06 * (i % 3)))
	k.box(Vector3(JETTY, -0.26, REACH * 0.5 - 0.6), Vector3(0.24, 0.20, length), BEAM)
	for z: float in [-1.1, 2.2, 5.6, REACH - 0.15]:
		s.limb(Vector3(JETTY - 0.24, LOW, z), Vector3(JETTY - 0.24, 0.62, z), 0.12, 0.105, BEAM.lightened(0.05), false, 9)
		s.ball(Vector3(JETTY - 0.24, 0.64, z), Vector3(0.14, 0.08, 0.14), HONEY, Basis.IDENTITY, 7)
		for j in 3:
			s.ring(Vector3(JETTY - 0.24, 0.16 + j * 0.075, z), Vector2(0.118, 0.118), 0.036, ROPE.darkened(0.06 * (j % 2)))
	ShipDock._console(k, CONSOLE)
	for side: float in [-1.0, 1.0]:
		var bend := _bend(side)
		var last := bend.size() - 1
		for i in last:
			for part in 3:
				var a: Vector3 = (bend[i] as Vector3).lerp(bend[i + 1], part / 3.0)
				var b: Vector3 = (bend[i] as Vector3).lerp(bend[i + 1], (part + 1) / 3.0)
				var t := (i + part / 3.0) / last
				s.limb(a, b, lerpf(0.27, 0.155, t), lerpf(0.235, 0.135, t), TRUNK.darkened(0.08 * ((i * 3 + part) % 2)), false, 12)
		s.ball(bend[last], Vector3(0.19, 0.17, 0.19), TRUNK.darkened(0.1), Basis.IDENTITY, 8)
		for i in 3:
			var a := TAU * i / 3.0 + 0.4
			s.ball((bend[last] as Vector3) + Vector3(cos(a) * 0.20, -0.14, sin(a) * 0.20), Vector3(0.14, 0.15, 0.14), CocoModel.HUSK.lightened(0.05 * i), Basis.IDENTITY, 8)
		# Rope wound round it where the sling is tied.
		for j in 6:
			s.ring((bend[2] as Vector3) + Vector3(-side * 0.012 * j, 0.10 + 0.075 * j, 0), Vector2(0.232, 0.232), 0.040, ROPE.darkened(0.06 * (j % 2)))
	# A lantern made of half a shell hangs from the left palm, over the jetty.
	var lamp := Vector3(JETTY + 0.10, 1.72, PALM_Z - 0.62)
	s.limb((_bend(-1.0)[4] as Vector3), lamp + Vector3(0, 0.62, 0), 0.050, 0.038, TRUNK.darkened(0.2), true, 8)
	s.limb(lamp + Vector3.UP * 0.62, lamp + Vector3.UP * 0.12, 0.028, 0.028, ROPE, false, 6)
	s.ball(lamp + Vector3.UP * 0.07, Vector3(0.17, 0.12, 0.17), CocoModel.HUSK, Basis.IDENTITY, 9)
	s.ball(lamp - Vector3.UP * 0.02, Vector3(0.125, 0.135, 0.125), MeshKit.glow(Color("ffd18d"), 0.65), Basis.IDENTITY, 8)
	# A tub of flowers at the end of the jetty.
	var tub := Vector3(JETTY + 0.08, 0, REACH - 0.32)
	s.limb(tub, tub + Vector3.UP * 0.26, 0.17, 0.20, CocoModel.HUSK.darkened(0.1), true, 11)
	s.ball(tub + Vector3.UP * 0.30, Vector3(0.19, 0.06, 0.19), Color("6b4a2f"), Basis.IDENTITY, 8)
	for n in 5:
		var a := TAU * n / 5.0
		s.ball(tub + Vector3(cos(a) * 0.09, 0.36, sin(a) * 0.09), Vector3(0.07, 0.05, 0.07), LEAF.lightened(0.05 * n), Basis.IDENTITY, 6)
		s.flower(tub + Vector3(cos(a) * 0.10, 0.44 + 0.03 * (n % 2), sin(a) * 0.10), 0.055, [Color("f08a9b"), Color("ffd166"), Color("f6f0e6")][n % 3], Color("f0b945"), Basis(Vector3.RIGHT, PI / 2 + 0.3))
	DeepLooks.join(k, s)


## What stands and hangs in the water: the long legs and the sling.
static func _under(k: MeshKit) -> void:
	var s := Soft.new()
	for x: float in [-2.2, 0.0, 2.2, 4.3]:
		s.limb(Vector3(x, -9.0, -1.38), Vector3(x, LOW, -1.38), 0.11, 0.11, BEAM, false, 9)
	for z: float in [-1.1, 2.2, 5.6, REACH - 0.15]:
		s.limb(Vector3(JETTY - 0.24, -9.0, z), Vector3(JETTY - 0.24, LOW, z), 0.12, 0.12, BEAM.lightened(0.05), false, 9)
	for side: float in [-1.0, 1.0]:
		s.limb(Vector3(side * 3.55, -9.0, PALM_Z), Vector3(side * 3.72, LOW, PALM_Z), 0.27, 0.27, TRUNK.darkened(0.08), false, 12)
	# The sling: two ropes under the belly and a net of short ones between them.
	var ropes: Array = [[], []]
	for n in 2:
		var z := BERTH_OUT + (-0.35 if n == 0 else 0.95)
		ropes[n].append(Vector3(-3.72, 1.08, PALM_Z))
		for i in 17:
			var a := lerpf(PI * 1.02, TAU - PI * 0.02, i / 16.0)
			ropes[n].append(Vector3(cos(a) * 3.16, SEA + 0.16 + sin(a) * 2.80, z))
		ropes[n].append(Vector3(3.72, 1.08, PALM_Z))
		HazelnutModel.line(s, ropes[n], 0.050, 0.050, ROPE.darkened(0.05 * n), 7)
	for i in range(2, 17, 2):
		s.limb(ropes[0][i], ropes[1][mini(i + 1, 17)], 0.026, 0.026, ROPE.darkened(0.1), false, 6)
		s.limb(ropes[1][i], ropes[0][mini(i + 1, 17)], 0.026, 0.026, ROPE.darkened(0.1), false, 6)
	DeepLooks.join(k, s)


static func setup(base: Base, dock: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._block(body, Vector3(0, -0.08, -1.37), Vector3(9.0, 0.16, 0.30))
	base._block(body, Vector3(JETTY, -0.08, REACH * 0.5 - 0.6), Vector3(0.66, 0.16, REACH + 1.2))
	for z: float in [-1.1, 2.2, 5.6, REACH - 0.15]:
		base._block(body, Vector3(JETTY - 0.24, -0.4, z), Vector3(0.26, 2.0, 0.26))
	for side: float in [-1.0, 1.0]:
		base._block(body, Vector3(side * 3.90, -0.6, PALM_Z), Vector3(0.44, 6.0, 0.44))
	base._block(body, CONSOLE + Vector3(0, 0.45, 0), Vector3(0.26, 0.90, 0.26))
	base._glow(root, Vector3(JETTY + 0.10, 1.70, PALM_Z - 0.62), Color("ffcd8b"), 8.0, 1.3)
	if _crown == null:
		var kit := MeshKit.new()
		_leaves(kit, Vector3.ZERO)
		_crown = kit.commit()
		var deep := MeshKit.new()
		_under(deep)
		_below = deep.commit()
	WalnutModel.mesh(root, WalnutModel._make("coco_dock", _above))
	WalnutModel.mesh(root, _below)
	var crowns: Array[MeshInstance3D] = []
	for side: float in [-1.0, 1.0]:
		var crown := WalnutModel.mesh(root, _crown, Scenery.material(0.02))
		crown.position = _bend(side)[-1]
		crowns.append(crown)
	dock.parts["crowns"] = crowns
	ShipDock.make_lines(dock, root)


## Where the mooring lines start: the walkway behind, the jetty and the right palm.
static func post(i: int) -> Vector3:
	return [Vector3(-2.2, 0.02, -1.25), Vector3(2.2, 0.02, -1.25), Vector3(JETTY - 0.20, 0.34, REACH - 0.15), Vector3(3.78, 0.95, PALM_Z)][i]


## And where they're tied on the ship, from its middle: the rope round its sand.
static func cleat(i: int) -> Vector3:
	return [Vector3(-1.0, 2.08, -1.92), Vector3(1.0, 2.08, -1.92), Vector3(-1.35, 2.08, 1.42), Vector3(1.55, 2.08, 0.95)][i]


## Cells the sling covers, as seen from the dock: its own and three out, and each side.
static func cells(c: Vector3i, dir: int) -> Array[Vector3i]:
	var out := -Pieces.DIRS[dir]
	var side := Pieces.DIRS[(dir + 1) % 4]
	var list: Array[Vector3i] = []
	for along in 4:
		for across in [-1, 0, 1]:
			list.append(c + out * along + side * across)
	return list


## Why it can't go here, or "".
static func why_not(base: Base, c: Vector3i, dir: int) -> String:
	for cell: Vector3i in cells(c, dir):
		if cell == c:
			continue
		if base.slots.has(Base.key(cell, 0)) or base.slots.has(Base.key(cell, 1)):
			return "Leave open water three cells out and one to each side"
		for d in 4:
			if base.slots.has(Base.edge_key(cell, d)):
				return "Leave open water three cells out and one to each side"
		# Rooms down there would be in its way as well.
		for y in [-1, -2]:
			if base.is_room(cell + Vector3i(0, y, 0)):
				return "There's a room under the water here"
	var at := Pieces.center(c)
	var turn := Pieces.dir_basis(dir)
	for z: float in [1.0, 3.5, 6.0, 8.5]:
		for x: float in [-2.4, 0.0, 2.4]:
			if base._ground_max(at + turn * Vector3(x, 0, z), 0.6) > -DEEP:
				return "Too shallow. A Coconut needs 4 m of water, like off the end of the pier"
	if base._ground_max(at + turn * Vector3(0, 0, LANE), 3.0) > -DEEP:
		return "Leave deep water in front, for the way in"
	return ""


## A floor or a room can't go where the sling hangs.
static func claimed(base: Base, c: Vector3i) -> bool:
	if c.y > 0 or c.y < -2:
		return false
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			var p := base.piece_in(Base.key(Vector3i(c.x + dx, 0, c.z + dz), 1))
			if p != null and p.kind == KIND and Vector3i(c.x, 0, c.z) != p.cell and Vector3i(c.x, 0, c.z) in cells(p.cell, p.dir):
				return true
	return false


## Places to step off, as seen from the dock.
static func exits() -> Array[Vector3]:
	return [Vector3(0, 0, -1.88), Vector3(-0.9, 0, -1.88), Vector3(0.9, 0, -1.88), Vector3(JETTY + 0.06, 0, 1.0), Vector3(JETTY + 0.06, 0, 3.6), Vector3(JETTY + 0.06, 0, 6.6)]
