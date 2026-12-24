class_name StarScope
extends RefCounted
## A small brass telescope on three legs. There's one on the rim of the Dandelion too.

const KIND := "telescope"
const HIGH := 1.22                     # where the tube turns, over the ground
const SIZE := Vector3(0.62, 1.50, 0.62)
const PIECES := {
	KIND: {"name": "Telescope", "tab": "Garden", "slot": "free", "cost": {"copper": 4, "glass": 2, "plank": 2}, "size": SIZE, "dry": true,
		"about": "Look for star pictures at night, and give a star a name. By day it brings the islands close"},
}
const BRASS := Color("edbb75")
const DARK := Color("b9824a")
const WOOD := Color("9d7049")
## On the balloon: at the back of the rim, for whoever isn't flying.
const RIM := Vector3(0.0, 1.17, 1.50)


static func build(k: MeshKit, kind: String) -> bool:
	if kind != KIND:
		return false
	_legs(k)
	var tube := MeshKit.new()
	_tube(tube)
	var turn := Transform3D(Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.42), Vector3(0, HIGH, 0))
	k.verts.append_array(turn * tube.verts)
	k.norms.append_array(Transform3D(turn.basis, Vector3.ZERO) * tube.norms)
	k.cols.append_array(tube.cols)
	return true


static func _legs(k: MeshKit) -> void:
	var s := Soft.new()
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		var out := Vector3(sin(a), 0, cos(a))
		s.chain([Vector3.UP * (HIGH - 0.12) + out * 0.05, Vector3.UP * 0.55 + out * 0.17, Vector3.UP * 0.03 + out * 0.30], [0.034, 0.030, 0.026], func(_n: int) -> Color: return WOOD)
		s.ball(Vector3.UP * 0.03 + out * 0.30, Vector3(0.042, 0.030, 0.042), DARK, Basis.IDENTITY, 7)
		s.ring(Vector3.UP * 0.55 + out * 0.17, Vector2(0.040, 0.040), 0.012, BRASS)
	s.ball(Vector3.UP * (HIGH - 0.10), Vector3(0.085, 0.060, 0.085), WOOD.darkened(0.1), Basis.IDENTITY, 9)
	s.limb(Vector3.UP * (HIGH - 0.09), Vector3.UP * (HIGH - 0.02), 0.030, 0.026, BRASS, true, 9)
	DeepLooks.join(k, s)


## Along -Z, turning round the origin. Three pieces that slide into each other.
static func _tube(k: MeshKit) -> void:
	var s := Soft.new()
	s.limb(Vector3(0, 0.02, 0.10), Vector3(0, 0.02, -0.40), 0.066, 0.074, BRASS, false, 16)
	s.limb(Vector3(0, 0.02, 0.27), Vector3(0, 0.02, 0.08), 0.046, 0.050, BRASS.lightened(0.10), false, 14)
	for ring: Vector3 in [Vector3(-0.40, 0.080, 0.020), Vector3(-0.20, 0.072, 0.012), Vector3(0.10, 0.068, 0.016), Vector3(0.27, 0.050, 0.016)]:
		s.ring(Vector3(0, 0.02, ring.x), Vector2(ring.y, ring.y), ring.z, DARK if ring.x != 0.10 else BRASS.lightened(0.2), Basis(Vector3.RIGHT, PI / 2))
	s.ball(Vector3(0, 0.02, -0.392), Vector3(0.068, 0.068, 0.018), Color("a9d6e0"), Basis.IDENTITY, 9)
	s.ball(Vector3(0, 0.02, 0.262), Vector3(0.040, 0.040, 0.016), Color("4a3b35"), Basis.IDENTITY, 7)
	s.ball(Vector3(0, -0.035, 0), Vector3(0.045, 0.040, 0.055), DARK, Basis.IDENTITY, 7)
	s.limb(Vector3(-0.085, 0.02, 0), Vector3(0.085, 0.02, 0), 0.016, 0.016, DARK, true, 8)
	DeepLooks.join(k, s)


static func tube_mesh() -> ArrayMesh:
	return WalnutModel._make("telescope_tube", _tube)


static func legs_mesh() -> ArrayMesh:
	return WalnutModel._make("telescope_legs", _legs)


static func furnish(base: Base, p: Base.Piece, root: Node3D, body: StaticBody3D) -> void:
	base._block(body, Vector3(0, 0.62, 0), Vector3(0.44, 1.24, 0.44))
	base._mesh(root, legs_mesh())
	var tube := base._mesh(root, tube_mesh())
	tube.position.y = HIGH
	tube.basis = Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, 0.42)
	p.parts["tube"] = tube


## The one on the balloon stands on a little brass foot on the rim.
static func on_rim(parent: Node3D) -> MeshInstance3D:
	WalnutModel.mesh(parent, WalnutModel._make("telescope_foot", func(k: MeshKit) -> void:
		var s := Soft.new()
		s.limb(RIM - Vector3.UP * 0.34, RIM - Vector3.UP * 0.03, 0.042, 0.026, DARK, true, 10)
		s.ball(RIM - Vector3.UP * 0.32, Vector3(0.085, 0.045, 0.085), BRASS, Basis.IDENTITY, 8)
		DeepLooks.join(k, s)))
	var tube := WalnutModel.mesh(parent, tube_mesh())
	tube.position = RIM
	tube.basis = Basis(Vector3.UP, PI - 0.5) * Basis(Vector3.RIGHT, 0.38)
	return tube


## The tube of a telescope by its number: a piece, or minus the ship it's on.
static func tube_of(world: World, id: int) -> Node3D:
	if id > 0:
		var p: Base.Piece = world.base.pieces.get(id)
		var tube: Variant = p.parts.get("tube") if p != null and p.kind == KIND else null
		return tube if is_instance_valid(tube) else null
	var ship := world.shipyard.ships.get(-id) as Balloon if id < 0 else null
	return ship._model.scope if ship != null else null


static func use(h: Hands, p: Base.Piece, go: bool) -> bool:
	var tube := tube_of(h.player.world, p.id)
	if tube == null or h.player.swimming:
		return false
	h.player.world.stars.offer(h, tube, p.id, go)
	return not h.player.building() or go


## In the basket: looking at it, from close by.
static func in_basket(h: Hands, ship: Balloon, go: bool) -> bool:
	var who := h.player
	var to := ship.drawn() * RIM - who.eye()
	if to.length() > 1.9 or to.normalized().dot(who.look_basis() * Vector3.FORWARD) < 0.93:
		return false
	who.world.stars.offer(h, ship._model.scope, -ship.id, go)
	return true
