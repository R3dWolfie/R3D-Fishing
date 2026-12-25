class_name BalloonStage
extends RefCounted
## Where the balloon lives: a round stage of boards with a bell post, a lantern and a paper
## windmill. It stands on a beach, a meadow or a deck, with nothing but sky over it.

const KIND := "balloon_stage"
const TOP := 0.09                  # the boards, over the middle of the cell
const R := 1.90
const CONSOLE := Vector3(1.31, TOP, -1.31)
const POLE := Vector3(-1.31, TOP, -1.31)
const MILL := Vector3(-1.31, 2.16, -1.31)      # the hub of the windmill
const LOW := 1.35                  # how far the ground may lie below
const LAND := 4.6                  # how far over it the balloon lets itself down from

const IDEAS := {
	"balloon": {"name": "Dandelion balloon", "about": "A hot air balloon for four, to float over all the islands", "price": 540, "needs": "acorn", "branch": "Sea", "card": Vector2i(3, 1), "pieces": [KIND],
		"tip": "Put a balloon stage on a beach or a deck with open sky, and build the Dandelion at its post"},
}
const PIECES := {
	KIND: {"name": "Balloon stage", "tab": "Docks", "slot": "volume", "cost": {"plank": 12, "rope": 4, "fibre": 4},
		"about": "Build and tie up the Dandelion, a hot air balloon. Goes on a beach, a meadow or a deck with open sky over it"},
}

static var _mill: ArrayMesh


static func model(k: MeshKit) -> void:
	var s := Soft.new()
	# Boards in a round, each with its own tone, on a thick edge.
	for i in 11:
		var z := -1.70 + 0.34 * i
		var half := sqrt(maxf(0.0, (R - 0.03) ** 2 - (absf(z) + 0.13) ** 2))
		if half > 0.12:
			RoundLooks._board(k, Vector3(0, TOP - 0.05, z), Vector3(half * 2.0, 0.10, 0.325), 0.06, 0.03, ShipDock.HONEY.darkened(0.06 * (i % 3)))
	s.ball(Vector3(0, TOP - 0.085, 0), Vector3(R, 0.035, R), ShipDock.BEAM.lightened(0.02), Basis.IDENTITY, 12)       # no gaps between them and the edge
	s.ring(Vector3(0, TOP - 0.06, 0), Vector2(R, R), 0.085, ShipDock.BEAM.lightened(0.06))
	s.ring(Vector3(0, TOP - 0.19, 0), Vector2(R - 0.16, R - 0.16), 0.075, ShipDock.BEAM)
	# A ring of rope for the basket to land in.
	for i in 2:
		s.ring(Vector3(0, TOP + 0.024 + 0.040 * i, 0), Vector2(1.60 - 0.025 * i, 1.60 - 0.025 * i), 0.030, ShipDock.ROPE.darkened(0.07 * i))
	ShipDock._console(k, CONSOLE)
	# The pole, with a lantern on a bent arm.
	s.limb(POLE - Vector3.UP * 0.10, MILL + Vector3.UP * 0.10, 0.062, 0.044, ShipDock.BEAM, true, 10)
	s.ball(MILL + Vector3.UP * 0.14, Vector3.ONE * 0.062, WalnutModel.BRASS, Basis.IDENTITY, 8)
	for y: float in [0.50, 0.57, 0.64]:
		s.ring(POLE + Vector3.UP * y, Vector2(0.066, 0.066), 0.018, ShipDock.ROPE)
	var out := Vector3(-0.707, 0, 0.707)
	var lamp := POLE + out * 0.27 + Vector3.UP * 1.22
	s.chain([POLE + Vector3.UP * 1.44, POLE + out * 0.13 + Vector3.UP * 1.56, POLE + out * 0.25 + Vector3.UP * 1.53, lamp + Vector3.UP * 0.15], [0.024, 0.021, 0.017, 0.012], func(_n: int) -> Color: return ShipDock.BEAM)
	s.ball(lamp, Vector3(0.105, 0.13, 0.105), MeshKit.glow(Color("ffd18d"), 0.65), Basis.IDENTITY, 8)
	s.ball(lamp + Vector3.UP * 0.125, Vector3(0.095, 0.04, 0.095), ShipDock.BEAM, Basis.IDENTITY, 7)
	DeepLooks.join(k, s)


## A paper windmill, four curled sails. The wind turns it round the z axis.
static func mill() -> ArrayMesh:
	if _mill == null:
		var k := MeshKit.new()
		var s := Soft.new()
		var tones: Array[Color] = [Color("e8806e"), Color("f4d27a"), Color("5f9d92"), Color("f0a6b2")]
		for i in 4:
			var turn := Basis(Vector3.BACK, PI / 2 * i)
			var rows: Array = []
			for a in 6:
				var t := a / 5.0
				var row: Array[Vector3] = []
				for b in 5:
					var u := b / 4.0
					# A square of paper whose one corner is folded over to the middle.
					row.append(turn * Vector3(0.30 * t * (1.0 - 0.18 * u), 0.26 * t * u, 0.02 + 0.10 * sin(u * PI * 0.9) * t))
				rows.append(row)
			s.sheet(rows, func(_a: int, b: int) -> Color: return tones[i].lightened(0.10 * (b % 2)), turn * Vector3(0.15, 0.1, -0.6), false, true)
		s.ball(Vector3(0, 0, 0.055), Vector3(0.042, 0.042, 0.032), WalnutModel.BRASS, Basis.IDENTITY, 7)
		DeepLooks.join(k, s)
		_mill = k.commit()
	return _mill


static func setup(base: Base, dock: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	# Round to stand on, as it's drawn.
	var disc := CylinderShape3D.new()
	disc.radius = R + 0.04
	disc.height = 0.24
	var col := CollisionShape3D.new()
	col.shape = disc
	col.position.y = TOP - 0.12
	body.add_child(col)
	base._block(body, CONSOLE + Vector3(0, 0.45, 0), Vector3(0.24, 0.90, 0.24))
	base._block(body, POLE + Vector3(0, 0.55, 0), Vector3(0.13, 1.1, 0.13))         # no higher: the balloon is taken for wider up there than it is
	base._glow(root, POLE + Vector3(-0.19, 1.22, 0.19), Color("ffcd8b"), 7.0, 1.2)
	if not base.slots.has(Base.key(dock.cell, 0)):
		base._legs(dock, root, LOW + 1.2, 1.0)
	var wheel := WalnutModel.mesh(root, mill(), Scenery.moving(Scenery.Motion.ROTOR))
	wheel.transform = Transform3D(Basis(Vector3.UP, PI + PI / 4), MILL + Vector3(-0.045, 0, -0.045))
	Settings.draw_until(wheel, 120.0)


static func held_at(dock: Base.Piece) -> Vector3:
	return dock.at() + Vector3.UP * (TOP + 0.115)


static func released_at(dock: Base.Piece) -> Vector3:
	return held_at(dock) + Vector3.UP * LAND


## Why it can't stand here, or "".
static func why_not(base: Base, c: Vector3i, _dir: int) -> String:
	var at := Pieces.center(c)
	var on_deck := Pieces.role(base.kind_in(Base.key(c, 0))) == "floor"
	if base.is_room(c) or base.has_hatch(c):
		return "Put it outside, on a beach or a deck"
	if not on_deck:
		var top := base._ground_max(at, 1.35)
		if at.y - base.world.ground_at(at + Vector3.UP * 0.6) > LOW:
			return "Closer to the ground, please" if top > -0.4 else "Put it on a beach, a meadow or a deck"
		if top > at.y + 0.06:
			return "The ground is in the way"
		if top < 0.15:
			return "Put it on a beach, a meadow or a deck"
	if not base.under_sky(at):
		return "The balloon needs open sky"
	if base.world.scenery.terrain.is_cut(at.x, at.z):
		return "The ground is in the way"
	if not base.world.harvest.trees_near(at, Balloon.CROWN + 0.3).is_empty():
		return "A tree is in the way"
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = Balloon.hull()
	q.collision_mask = World.SOLID
	for up: float in [0.30, LAND]:
		q.transform.origin = at + Vector3.UP * (TOP + up)
		if not base.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			return "The balloon needs more room round it"
	return ""
