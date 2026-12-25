class_name HouseboatDock
extends RefCounted
## The long slip for the Willow: a walkway behind, two long jetties either side that
## reach two cells out to sea, fat posts with rope, fenders, a lantern and a lifebuoy.

const BERTH_OUT := 3.35            # the boat's middle, out from the middle of the dock cell
const SIDE := 2.52                 # the middle of each jetty
const REACH := 6.05                # how far out the jetties run
const LANE := 10.6                 # where the boat lines up before it comes in
const SLIP := Vector2(BERTH_OUT - 0.6, REACH + 0.9)
const CONSOLE := Vector3(SIDE, 0, -1.05)
const PINE := Color("ad7951")
const HONEY := Color("e4b982")
const BEAM := Color("765139")
const ROPE := Color("e2c597")
const BUOY := Color("dd6a58")
const CREAM := Color("f8ecd2")

const IDEAS := {
	"houseboat": {"name": "Willow houseboat", "about": "A slow houseboat for six, with rooms you build on its deck", "price": 420, "needs": "acorn", "branch": "Sea", "card": Vector2i(3, 0), "pieces": ["houseboat_dock"]},
}
const PIECES := {
	"houseboat_dock": {"name": "Houseboat dock", "tab": "Docks", "slot": "volume", "cost": {"plank": 24, "rope": 8, "stone": 6},
		"about": "Build and tie up the Willow, a houseboat. Needs open water two cells out and one to each side"},
}


static func model(k: MeshKit) -> void:
	var length := REACH + 1.5
	var mid := (REACH - 1.5) * 0.5
	for s: float in [-1.0, 1.0]:
		var x := SIDE * s
		var boards := int(length / 0.42)
		for i in boards:
			var z := -1.5 + 0.21 + i * (length / boards)
			k.box(Vector3(x, -0.075, z), Vector3(0.40, 0.15, length / boards - 0.02), PINE.lightened(0.14 + 0.07 * (i % 3)))
		k.box(Vector3(x, -0.26, mid), Vector3(0.22, 0.22, length), BEAM)
		for z: float in [-1.22, 1.4, 4.0, REACH - 0.2]:
			var tall := 0.62 if z > 3.0 else 0.52
			k.rod(Vector3(x, -1.9, z), Vector3(x, tall, z), 0.15, 0.13, 8, BEAM.lightened(0.05))
			k.blob(Vector3(x, tall, z), Vector3(0.16, 0.09, 0.16), HONEY, 5, 9)
			for j in 4:
				k.rod(Vector3(x, 0.10 + j * 0.065, z), Vector3(x, 0.16 + j * 0.065, z), 0.165, 0.165, 9, ROPE.darkened(0.06 * (j % 2)), false)
		# Fat fenders along the inside, so the hull only ever bumps something soft.
		for i in 6:
			var z := -0.4 + i * 1.12
			k.rod(Vector3(s * (SIDE - 0.18), -0.06, z), Vector3(s * (SIDE - 0.22), -0.24, z), 0.014, 0.014, 4, ROPE, false)
			k.blob(Vector3(s * (SIDE - 0.23), -0.44, z), Vector3(0.075, 0.22, 0.10), ROPE.lightened(0.10), 6, 8)
			k.blob(Vector3(s * (SIDE - 0.23), -0.44, z), Vector3(0.08, 0.055, 0.105), Color("54887e"), 3, 8)
	# The walkway across the back, wide enough to step off onto.
	for i in 13:
		var x := -SIDE - 0.18 + i * (2.0 * SIDE + 0.36) / 13.0
		k.box(Vector3(x + 0.19, -0.075, -1.37), Vector3(0.38, 0.15, 0.30), HONEY.darkened(0.04 * (i % 2)))
	k.box(Vector3(0, -0.26, -1.37), Vector3(2.0 * SIDE, 0.2, 0.2), BEAM)
	ShipDock._console(k, CONSOLE)
	# The lantern post and the lifebuoy on the other jetty.
	var at := Vector3(-SIDE, 0, -1.0)
	k.rod(at, at + Vector3.UP * 2.2, 0.095, 0.075, 8, BEAM)
	var last := at + Vector3.UP * 2.16
	for i in range(1, 7):
		var a := PI * 0.62 * i / 6.0
		var next := at + Vector3(0.32 * (1.0 - cos(a)), 2.16 + 0.22 * sin(a), 0)
		k.rod(last, next, 0.040 - 0.003 * i, 0.037 - 0.003 * i, 6, BEAM, false)
		last = next
	var lamp := last - Vector3.UP * 0.34
	k.rod(lamp + Vector3.UP * 0.16, last, 0.012, 0.012, 4, ROPE, false)
	k.blob(lamp, Vector3(0.11, 0.14, 0.11), MeshKit.glow(Color("ffd18d"), 0.65), 5, 8)
	for y: float in [-0.13, 0.12]:
		k.rod(lamp + Vector3.UP * (y - 0.025), lamp + Vector3.UP * (y + 0.035), 0.11, 0.07, 8, WalnutModel.BRASS)
	var ring := Vector3(-SIDE, 0.95, 2.7)
	k.rod(ring + Vector3(0, -0.95, 0), ring + Vector3(0, 0.30, 0), 0.06, 0.05, 7, BEAM)
	for i in 14:
		var a := TAU * i / 14.0
		var b := TAU * (i + 1) / 14.0
		k.rod(ring + Vector3(0.07, cos(a) * 0.21, sin(a) * 0.21), ring + Vector3(0.07, cos(b) * 0.21, sin(b) * 0.21), 0.064, 0.064, 7, BUOY if (i / 2) % 2 else CREAM, false)
	# A little flower tub at the end of each jetty.
	for s: float in [-1.0, 1.0]:
		var tub := Vector3(s * SIDE, 0.0, REACH - 0.75)
		k.rod(tub, tub + Vector3.UP * 0.30, 0.17, 0.20, 9, BEAM.lightened(0.1))
		k.blob(tub + Vector3.UP * 0.32, Vector3(0.18, 0.06, 0.18), Color("6b4a2f"), 3, 9)
		for n in 5:
			var a := TAU * n / 5.0
			k.blob(tub + Vector3(cos(a) * 0.09, 0.42 + 0.03 * (n % 2), sin(a) * 0.09), Vector3(0.06, 0.05, 0.06), [Color("f08a9b"), Color("ffd166"), Color("f6f0e6")][n % 3], 3, 6)


static func setup(base: Base, dock: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	var length := REACH + 1.5
	var mid := (REACH - 1.5) * 0.5
	for s: float in [-1.0, 1.0]:
		base._block(body, Vector3(s * SIDE, -0.08, mid), Vector3(0.40, 0.16, length))
		for z: float in [-1.22, 1.4, 4.0, REACH - 0.2]:
			base._block(body, Vector3(s * SIDE, -0.35, z), Vector3(0.28, 1.9, 0.28))
	base._block(body, Vector3(-SIDE, 1.1, -1.0), Vector3(0.2, 2.2, 0.2))
	base._block(body, Vector3(0, -0.08, -1.37), Vector3(2.0 * SIDE + 0.4, 0.16, 0.30))
	base._block(body, CONSOLE + Vector3(0, 0.45, 0), Vector3(0.26, 0.90, 0.26))
	base._glow(root, Vector3(-SIDE + 0.4, 1.95, -1.0), Color("ffcd8b"), 9.0, 1.4)
	ShipDock.make_lines(dock, root)


## Where the mooring lines start, on the jetty posts.
static func post(i: int) -> Vector3:
	var side := -1.0 if i % 2 == 0 else 1.0
	return Vector3(side * SIDE, 0.2, REACH - 0.2 if i >= 2 else -1.22)


## And where they're tied on the boat, from its middle.
static func cleat(i: int) -> Vector3:
	var side := -1.0 if i % 2 == 0 else 1.0
	return Vector3(side * 1.9, 0.78, 2.6 if i >= 2 else -2.6)


## Cells the long slip covers, as seen from the dock: its own and two out, and each side.
static func cells(c: Vector3i, dir: int) -> Array[Vector3i]:
	var out := -Pieces.DIRS[dir]
	var side := Pieces.DIRS[(dir + 1) % 4]
	var list: Array[Vector3i] = []
	for along in 3:
		for across in [-1, 0, 1]:
			list.append(c + out * along + side * across)
	return list


## Why the long slip can't go here, or "".
static func why_not(base: Base, c: Vector3i, dir: int) -> String:
	for cell: Vector3i in cells(c, dir):
		if cell == c:
			continue
		if base.slots.has(Base.key(cell, 0)) or base.slots.has(Base.key(cell, 1)):
			return "Leave open water two cells out and one to each side"
		for d in 4:
			if base.slots.has(Base.edge_key(cell, d)):
				return "Leave open water two cells out and one to each side"
	var at := Pieces.center(c)
	var turn := Pieces.dir_basis(dir)
	for z: float in [0.0, 2.0, 4.0, 6.0]:
		for x: float in [-2.6, 0.0, 2.6]:
			if base._ground_max(at + turn * Vector3(x, 0, z), 0.6) > -0.9:
				return "The water is too shallow for a houseboat"
	var lane := at + turn * Vector3(0, 0, LANE)
	if base._ground_max(lane, 3.0) > -0.8:
		return "Leave open water in front, for the way in"
	return ""


## A floor or a room can't go where a long slip lies.
static func claimed(base: Base, c: Vector3i) -> bool:
	for dx in range(-3, 4):
		for dz in range(-3, 4):
			var p := base.piece_in(Base.key(Vector3i(c.x + dx, 0, c.z + dz), 1))
			if p != null and p.kind == ShipDock.HOUSEBOAT and c.y == 0 and c != p.cell and c in cells(p.cell, p.dir):
				return true
	return false


## Places to step off, as seen from the dock.
static func exits() -> Array[Vector3]:
	return [Vector3(0, 0, -1.88), Vector3(-0.9, 0, -1.88), Vector3(0.9, 0, -1.88), Vector3(-SIDE, 0, 0.4), Vector3(SIDE, 0, 0.4),
		Vector3(-SIDE, 0, 2.6), Vector3(SIDE, 0, 2.6), Vector3(-SIDE, 0, 4.6), Vector3(SIDE, 0, 4.6)]
