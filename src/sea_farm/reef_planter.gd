class_name ReefPlanter
## The sea's own bed: a great fluted shell full of sand with six roomy places.

const SIZE := Vector3(2.2, 0.6, 1.4)
const TOP := 0.385
const PIECES := {
	"reef_planter": {"name": "Reef planter", "tab": "Garden", "slot": "free", "cost": {"stone": 6, "sand": 4}, "size": SIZE, "wet": true,
		"about": "Six places for sea crops, on the sea floor. Plant, wait and pick like on land"},
}


static func center(slot: int) -> Vector3:
	return Vector3((slot % 3 - 1) * 0.6, TOP, -0.3 if slot < 3 else 0.3)


static func nearest(here: Vector3) -> int:
	return clampi(roundi(here.x / 0.6), -1, 1) + (1 if here.z < 0.0 else 4)


static func furnish(base: Base, body: StaticBody3D) -> void:
	base._block(body, Vector3(0, 0.21, 0), Vector3(1.7, 0.42, 1.25))
	base._block(body, Vector3(0, 0.23, 0), Vector3(2.1, 0.38, 0.7))
