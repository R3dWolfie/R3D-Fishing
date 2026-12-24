class_name ShipPicture
extends RefCounted
## A small picture of a ship, for the card of the idea that brings it. Its dock is a few
## sticks at that size.

## How each of them stands for it: seen from above by, turned by, what has to fit in, and
## the height of its middle.
const POSES := {
	Ship.WALNUT: [0.24, PI - 0.62, 2.60, 0.42],
	Ship.HAZELNUT: [0.16, PI - 0.36, 2.35, 0.38],
	Ship.ACORN: [0.20, PI - 0.95, 4.7, 1.45],
	Ship.WILLOW: [0.34, PI - 1.05, 7.6, 0.75],
	Ship.COCONUT: [0.10, PI - 0.24, 7.3, 0.42],
	Ship.BALLOON: [0.10, PI - 0.50, 13.2, 6.0],
}


## The picture for an idea with these pieces: the ship, when the first one is its dock.
static func name_for(piece: String) -> String:
	if ShipDock.is_dock(piece) and piece != ShipDock.POOL:
		return "ship:" + ShipDock.ship_kind(piece)
	return "piece:" + piece


## Puts it into a picture. Returns how much of it the camera should take in.
static func into(vp: SubViewport, kind: String) -> float:
	var pose: Array = POSES[kind]
	var hull := Node3D.new()
	hull.basis = Basis(Vector3.RIGHT, pose[0]) * Basis(Vector3.UP, pose[1])
	hull.position = -(hull.basis * Vector3(0, pose[3], 0))
	vp.add_child(hull)
	var model := {}
	match kind:
		Ship.HAZELNUT:
			model = HazelnutModel.dress(hull)
		Ship.ACORN:
			model = AcornModel.dress(hull)
		Ship.WILLOW:
			model = WillowModel.dress(hull)
			model.smoke.emitting = false
		Ship.COCONUT:
			model = CocoModel.dress(hull)
			CocoLooks.still(model)
		Ship.BALLOON:
			model = BalloonModel.dress(hull)
		_:
			model = WalnutModel.dress(hull)
	model.label.hide()
	ShipLooks.wear(model, kind, {}, Color(1, 1, 1, 0))
	return pose[2]
